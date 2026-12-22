import 'package:jitan_api_client/jitan_api_client.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:logging/logging.dart';

import '../today/today_controller.dart';
import 'away_reminder.dart';
import 'location_trust.dart';
import 'workplace_presence.dart';

final _log = Logger('geofencing');

/// What the phone reports about a location.
enum GeofenceChange { entered, stayed, left }

/// Turns the phone's geofence events into registrations (D32, D33). No time
/// rule lives here: the server rounds, and adds nothing to a running day.
///
/// - Entered: remember the moment, per location. Back at a recognised
///   location the same day, the employee is no longer away.
/// - Stayed [arrivalDelay] inside: register the start, at the moment of
///   entering. Without that moment nothing is registered: Jitan never guesses
///   an arrival (rule §10); Today still offers Start work.
/// - Left: only remembered, while the day runs. Leaving is not a finish.
/// - Stayed somewhere else than the location left: a trip, for the server to
///   judge (D40). Only passing through a location leaves them away from the
///   first one.
///
/// Android may deliver "stayed" late or not at all, so [catchUp] (the app
/// opens) and leaving apply the same rule from the stored moment of entering.
///
/// Arrivals and trips are kept on the phone until the server answers: no
/// connection, a server failure or an expired session keeps them for later;
/// only a refusal drops them (geofencing review, 2026-12-22).
class GeofenceEventHandler {
  GeofenceEventHandler({
    required this._api,
    required this._activities,
    required this._presence,
    required this._reminder,
    required this._trust,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final TimeRegistrationsApi _api;
  final ActivityApi _activities;
  final WorkplacePresence _presence;
  final AwayReminder _reminder;
  final LocationTrust _trust;
  final DateTime Function() _clock;

  /// How long inside before an arrival counts (D33).
  static const arrivalDelay = Duration(minutes: 5);

  /// How long away before Jitan asks "What happened?" (D32). Where this
  /// lives in the database is open (GAP-06, CLARIFY-04).
  static const questionAfter = Duration(hours: 1);

  Future<void> handle(GeofenceChange change, int addressId) => switch (change) {
    GeofenceChange.entered => _entered(addressId),
    GeofenceChange.stayed => _stayed(addressId),
    GeofenceChange.left => _left(addressId),
  };

  Future<void> _entered(int addressId) async {
    final now = _clock();
    // Told twice (geofences registered again): the first moment counts.
    if (await _presence.enteredAt(addressId) == null) {
      await _presence.entered(addressId, now);
      // Read where it happened: HR sees "Location may be faked" (2026-12-22).
      if (await _trust.lastLocationFaked()) await _presence.enteredFaked(addressId);
    }
    await _presence.nowInside(addressId);
    final away = await _presence.away();
    if (away == null) return;
    // A leaving from an earlier day not answered yet stays: Today still asks
    // about it, and it is no trip to today's place (geofencing review).
    if (!_sameDay(away.leftAt, now) && !away.onBreak) return;
    if (_sameDay(away.leftAt, now) && away.addressId != addressId && !away.onBreak) await _presence.rememberTripOrigin(away);
    await _presence.clearAway();
    await _reminder.cancel();
  }

  /// Sends what waits and registers an arrival whose "stayed" event never
  /// came.
  Future<void> catchUp() async {
    await _sendArrivals();
    await _sendTrips();
    for (final entered in await _presence.allEntered()) {
      if (_longEnough(entered.at)) await _stayed(entered.addressId);
    }
  }

  bool _longEnough(DateTime enteredAt) => _clock().difference(enteredAt) >= arrivalDelay;

  Future<void> _stayed(int addressId) async {
    final at = await _presence.enteredAt(addressId);
    final faked = await _presence.wasFaked(addressId);
    await _presence.clearEntered(addressId);
    if (at == null) {
      _log.info('Stayed at a location without having seen the arrival: nothing registered.');
      return;
    }
    await _presence.holdArrival(
      RegisterTimeRequest(
        boundary: RegistrationBoundary.start,
        method: TimeRegistrationMethod.geofence,
        entry: RegistrationEntry.now,
        at: at.toUtc(),
        addressId: addressId,
        locationFaked: faked,
      ),
    );
    // The day runs from this arrival, even before the server has it.
    await _presence.setWorkingOn(at.toLocal(), running: true);
    await _sendArrivals();
    final origin = await _presence.tripOrigin();
    if (origin == null) return;
    await _presence.clearTripOrigin();
    await _presence.holdTrip(
      TripRequest(fromAddressId: origin.addressId, toAddressId: addressId, leftAt: origin.leftAt, arrivedAt: at),
    );
    await _sendTrips();
  }

  /// Sends the waiting arrivals, oldest first. A retry is one on the server
  /// (the same moment, or a day already running, adds nothing).
  Future<void> _sendArrivals() async {
    for (final held in await _presence.heldArrivals()) {
      try {
        await _api.register(held.arrival);
      } on ApiClientException catch (e) {
        _log.warning('The arrival could not be sent: ${e.kind.name} ${e.statusCode ?? ''}');
        if (_tryLater(e)) return;
      }
      await _presence.clearHeldArrival(held.key);
    }
  }

  /// Sends the waiting trips, oldest first. Each is kept until the server
  /// answers (kilometres are paid): no connection or a server failure keeps
  /// it for later; only a refusal (4xx) drops it (review 2026-11-16).
  ///
  /// Each trip is confirmed by its own key, so a send running at the same
  /// time elsewhere (app and background) never removes another trip; a trip
  /// sent twice is one on the server (a retry changes nothing).
  Future<void> _sendTrips() async {
    for (final trip in await _presence.heldTrips()) {
      try {
        await _activities.registerTrip(trip);
      } on ApiClientException catch (e) {
        _log.warning('The trip could not be sent: ${e.kind.name} ${e.statusCode ?? ''}');
        if (_tryLater(e)) return;
      }
      await _presence.clearHeldTrip(trip);
    }
  }

  /// No answer, the server failed or is busy, or the session expired (sent
  /// once the employee signs in again): it may still be stored.
  static bool _tryLater(ApiClientException e) {
    final status = e.statusCode ?? 0;
    return e.kind == ApiFailureKind.network || status >= 500 || status == 429 || status == 408 || status == 401;
  }

  Future<void> _left(int addressId) async {
    final entered = await _presence.enteredAt(addressId);
    if (entered != null && _longEnough(entered)) await _stayed(addressId);
    await _presence.clearEntered(addressId);
    if (await _presence.inside() == addressId) await _presence.clearInside();
    // Only passing through: they are still away from where they came from.
    final origin = await _presence.tripOrigin();
    await _presence.clearTripOrigin();
    final from = origin?.addressId ?? addressId;
    final at = origin?.leftAt ?? _clock();
    try {
      final day = await _api.today();
      final running = TodayController.phaseOf(day) == TodayPhase.working;
      await _presence.setWorkingOn(_clock(), running: running);
      if (running) await _remember(from, at, ask: true);
    } on ApiClientException catch (e) {
      // Offline: remembered, as Today only shows it while the day runs. The
      // question is only set for a day the phone last saw running, so it
      // never comes for one that isn't (geofencing review, 2026-12-22).
      _log.warning('The day could not be read on leaving: ${e.kind.name} ${e.statusCode ?? ''}');
      await _remember(from, at, ask: await _presence.workingOn(_clock()));
    }
  }

  Future<void> _remember(int addressId, DateTime at, {required bool ask}) async {
    await _presence.left(addressId, at);
    if (ask) await _reminder.schedule(at.add(questionAfter));
  }

  static bool _sameDay(DateTime a, DateTime b) {
    final x = a.toLocal(), y = b.toLocal();
    return x.year == y.year && x.month == y.month && x.day == y.day;
  }
}
