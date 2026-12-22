import 'dart:io';

import 'package:jitan_models/jitan_models.dart' as jitan;
import 'package:logging/logging.dart';
import 'package:native_geofence/native_geofence.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../device/secure_store.dart';
import 'geofence_background.dart';
import 'geofence_event_handler.dart';

/// Keeps the phone's geofences equal to the recognised locations. The only
/// place that knows the geofencing plugin, with [onGeofenceEvent].
abstract interface class LocationWatcher {
  /// Whether the phone accepted them.
  Future<bool> watch(List<jitan.WatchedPlace> places);

  /// How many places the phone can watch at once.
  int get maxPlaces;

  /// Stops all detection (the employee is on QR / manual).
  Future<void> stop();
}

class NativeLocationWatcher implements LocationWatcher {
  const NativeLocationWatcher(this._store);

  final SecureStore _store;

  static const _prefix = 'location-';
  static const _installKey = 'presence.installedAt';

  /// Android's limit per app is 100 geofences, an iPhone's 20 regions.
  @override
  int get maxPlaces => Platform.isIOS ? 20 : 100;

  static String idOf(int addressId) => '$_prefix$addressId';

  /// The location of a geofence id; `null` for anything else.
  static int? addressIdOf(String id) => id.startsWith(_prefix) ? int.tryParse(id.substring(_prefix.length)) : null;

  Geofence _geofence(jitan.WatchedPlace place) => Geofence(
    id: idOf(place.id),
    location: Location(latitude: place.point.latitude, longitude: place.point.longitude),
    radiusMeters: place.radiusMeters.toDouble(),
    triggers: {GeofenceEvent.enter, GeofenceEvent.dwell, GeofenceEvent.exit},
    // Already inside when the geofence is added counts as entering.
    iosSettings: const IosGeofenceSettings(initialTrigger: true),
    androidSettings: const AndroidGeofenceSettings(
      initialTriggers: {GeofenceEvent.enter},
      loiteringDelay: GeofenceEventHandler.arrivalDelay,
    ),
  );

  static bool _same(ActiveGeofence active, Geofence wanted) =>
      active.radiusMeters == wanted.radiusMeters &&
      active.location.latitude == wanted.location.latitude &&
      active.location.longitude == wanted.location.longitude;

  /// The phone can refuse (Google Location Accuracy off, too many
  /// geofences). The employee can still register by hand, and Profile /
  /// Location permission says so.
  @override
  Future<bool> watch(List<jitan.WatchedPlace> places) async {
    try {
      await _watch(places);
      return true;
    } on NativeGeofenceException catch (e) {
      Logger('geofencing').warning('The phone refused the geofences: ${e.code.name}');
      return false;
    }
  }

  /// Android drops an app's geofences when the app is installed or updated,
  /// while the plugin still lists them: registered again once per install.
  Future<void> _restoreAfterInstall() async {
    final info = await PackageInfo.fromPlatform();
    final installed = info.updateTime?.toIso8601String() ?? info.buildNumber;
    if (await _store.read(_installKey) == installed) return;
    await NativeGeofenceManager.instance.reCreateAfterReboot();
    await _store.write(_installKey, installed);
  }

  Future<void> _watch(List<jitan.WatchedPlace> places) async {
    await NativeGeofenceManager.instance.initialize();
    await _restoreAfterInstall();
    final wanted = {for (final place in places) idOf(place.id): _geofence(place)};
    final active = await NativeGeofenceManager.instance.getRegisteredGeofences();
    for (final geofence in active) {
      final next = wanted[geofence.id];
      if (next == null || !_same(geofence, next)) {
        await NativeGeofenceManager.instance.removeGeofenceById(geofence.id);
      } else {
        wanted.remove(geofence.id);
      }
    }
    for (final geofence in wanted.values) {
      await NativeGeofenceManager.instance.createGeofence(geofence, onGeofenceEvent);
    }
  }

  @override
  Future<void> stop() async {
    await NativeGeofenceManager.instance.initialize();
    await NativeGeofenceManager.instance.removeAllGeofences();
  }
}
