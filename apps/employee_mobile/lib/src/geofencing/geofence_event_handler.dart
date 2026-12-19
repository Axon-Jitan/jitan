import 'package:jitan_api_client/jitan_api_client.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:logging/logging.dart';

import '../today/today_controller.dart';
import 'away_reminder.dart';
import 'workplace_presence.dart';

final _log = Logger('geofencing');

/// What the phone reports about a location.
enum GeofenceChange { entered, stayed, left }

/// Turns the phone's geofence events into registrations (D32, D33). No time
/// rule lives here: the server rounds, and adds nothing to a running day.
///
/// - Entered: remember the moment. Back at a recognised location, the employee
///   is no longer away.
/// - Stayed [arrivalDelay] inside: register the start, at the moment of
///   entering.
/// - Left: only remembered, while the day runs. Leaving is not a finish.
/// - Stayed somewhere else than the location left: a trip, for the server to
///   judge (D40). Only passing through a location leaves them away from the
///   first one.
///
/// Android may deliver "stayed" late or not at all, so [catchUp] (the app
/// opens) and leaving apply the same rule from the stored moment of entering.
///
/// A start that can't be sent is lost here and the Today screen still offers
/// Start work; queueing waits for PRODUCT-CLARIFY-OFFLINE.
class GeofenceEventHandler {
  GeofenceEventHandler({
    required this._api,
    required this._activities,
    required this._presence,
    required this._reminder,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final TimeRegistrationsApi _api;
  final ActivityApi _activities;
  final WorkplacePresence _presence;
  final AwayReminder _reminder;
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
    // Told twice (geofences registered again): the first moment counts.
    if (await _presence.enteredAt(addressId) == null) await _presence.entered(addressId, _clock());
    await _presence.nowInside(addressId);
    final away = await _presence.away();
    if (away != null && away.addressId != addressId && !away.onBreak) await _presence.rememberTripOrigin(away);
    await _presence.clearAway();
    await _reminder.cancel();
  }

  /// Registers an arrival whose "stayed" event never came.
  Future<void> catchUp() async {
    await _sendTrip();
    final entered = await _presence.lastEntered();
    if (entered != null && _longEnough(entered.at)) await _stayed(entered.addressId);
  }

  bool _longEnough(DateTime enteredAt) => _clock().difference(enteredAt) >= arrivalDelay;

  Future<void> _stayed(int addressId) async {
    final at = await _presence.enteredAt(addressId) ?? _clock().subtract(arrivalDelay);
    await _presence.clearEntered();
    try {
      await _api.register(
        RegisterTimeRequest(
          boundary: RegistrationBoundary.start,
          method: TimeRegistrationMethod.geofence,
          entry: RegistrationEntry.now,
          at: at.toUtc(),
          addressId: addressId,
        ),
      );
    } on ApiClientException catch (e) {
      _log.warning('The arrival could not be sent: ${e.kind.name} ${e.statusCode ?? ''}');
    }
    final origin = await _presence.tripOrigin();
    if (origin == null) return;
    await _presence.clearTripOrigin();
    await _presence.holdTrip(
      TripRequest(fromAddressId: origin.addressId, toAddressId: addressId, leftAt: origin.leftAt, arrivedAt: at),
    );
    await _sendTrip();
  }

  /// Sends the waiting trips, oldest first. Each is kept until the server
  /// answers (kilometres are paid): no connection or a server failure keeps
  /// it for later; only a refusal (4xx) drops it (review 2026-11-16).
  ///
  /// Each trip is confirmed by its own key, so a send running at the same
  /// time elsewhere (app and background) never removes another trip; a trip
  /// sent twice is one on the server (a retry changes nothing).
  Future<void> _sendTrip() async {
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

  /// No answer, the server failed or is busy: the trip may still be stored.
  static bool _tryLater(ApiClientException e) {
    final status = e.statusCode ?? 0;
    return e.kind == ApiFailureKind.network || status >= 500 || status == 429 || status == 408;
  }

  Future<void> _left(int addressId) async {
    final entered = await _presence.enteredAt(addressId);
    if (entered != null && _longEnough(entered)) await _stayed(addressId);
    await _presence.clearEntered();
    if (await _presence.inside() == addressId) await _presence.clearInside();
    // Only passing through: they are still away from where they came from.
    final origin = await _presence.tripOrigin();
    await _presence.clearTripOrigin();
    final from = origin?.addressId ?? addressId;
    final at = origin?.leftAt ?? _clock();
    try {
      final day = await _api.today();
      if (TodayController.phaseOf(day) == TodayPhase.working) await _remember(from, at);
    } on ApiClientException catch (e) {
      // Offline: remember it. Today only shows it while the day is running.
      _log.warning('The day could not be read on leaving: ${e.kind.name} ${e.statusCode ?? ''}');
      await _remember(from, at);
    }
  }

  Future<void> _remember(int addressId, DateTime at) async {
    await _presence.left(addressId, at);
    await _reminder.schedule(at.add(questionAfter));
  }
}
