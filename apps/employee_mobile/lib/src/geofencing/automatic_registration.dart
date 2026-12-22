import 'package:jitan_api_client/jitan_api_client.dart';
import 'package:logging/logging.dart';

import '../device/device_settings.dart';
import '../device/permissions_gateway.dart';
import 'away_reminder.dart';
import 'geofence_event_handler.dart';
import 'location_watcher.dart';
import 'place_watcher.dart';
import 'workplace_presence.dart';

final _log = Logger('geofencing');

/// Turns detection on or off for the method the employee chose, each time
/// the app opens or comes back. Only an employee on Automatic is ever
/// watched, and only with their permission (D30).
class AutomaticRegistration {
  const AutomaticRegistration({
    required this._settings,
    required this._permissions,
    required this._places,
    required this._watcher,
    required this._presence,
    required this._reminder,
    required this._events,
  });

  final DeviceSettings _settings;
  final PermissionsGateway _permissions;
  final PlaceWatcher _places;
  final LocationWatcher _watcher;
  final WorkplacePresence _presence;
  final AwayReminder _reminder;
  final GeofenceEventHandler _events;

  /// The app is open: an arrival the system did not finish reporting.
  Future<void> catchUp() => _events.catchUp();

  /// The app comes back: what the system did not finish reporting, and the
  /// places when they are due, so a place HR added is soon watched.
  Future<void> resume() async {
    await _events.catchUp();
    if (await _settings.registrationMethod() == RegistrationMethod.automatic) await _places.refreshIfDue();
  }

  Future<void> start() async {
    try {
      if (await _settings.registrationMethod() != RegistrationMethod.automatic) return await _stopWatching();
      if (!await _permissions.requestLocation() || !await _permissions.requestBackgroundLocation()) {
        // Permission taken away in the phone's settings: nothing watches any
        // more, so nothing pretends to (geofencing review, 2026-12-22).
        // Profile / Location permission says it is off.
        return await _stopWatching();
      }
      await _places.refresh();
      await _events.catchUp();
    } on ApiClientException catch (e) {
      // The geofences already on the phone keep working; tried again next time.
      _log.warning('Locations could not be loaded: ${e.kind.name} ${e.statusCode ?? ''}');
    }
  }

  /// Signed out: the phone stops watching where they are, and the question
  /// "What happened?" is no longer sent (geofencing review, 2026-12-22).
  /// What it remembered stays for the same employee signing in again
  /// ([WorkplacePresence.belongTo] drops it for anyone else).
  Future<void> stop() async {
    await _stopWatching();
    await _reminder.cancel();
  }

  /// Nobody watches any more: where the phone is, is no longer known.
  Future<void> _stopWatching() async {
    await _presence.clearInside();
    await _watcher.stop();
  }
}
