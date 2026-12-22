import 'dart:math' as math;

import 'package:jitan_api_client/jitan_api_client.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:logging/logging.dart';

import 'location_watcher.dart';
import 'workplace_presence.dart';

final _log = Logger('geofencing');

/// Loads the places to watch and hands the phone as many as it can take,
/// the nearest first (geofencing review, 2026-12-22). Android watches at
/// most 100 places per app and an iPhone 20 ([LocationWatcher.maxPlaces]);
/// with every project's site in the list, a phone past its limit used to
/// refuse them all.
///
/// Used when the app opens and, from the background, after a geofence event
/// ([refreshIfDue]), so a place HR adds is watched without opening the app.
class PlaceWatcher {
  const PlaceWatcher({required this._locations, required this._watcher, required this._presence, DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final LocationsApi _locations;
  final LocationWatcher _watcher;
  final WorkplacePresence _presence;
  final DateTime Function() _clock;

  /// How often the background loads the places again.
  static const refreshEvery = Duration(hours: 6);

  /// Loads the places and watches the nearest the phone can take. Throws
  /// [ApiClientException] when they can't be loaded; the geofences already
  /// on the phone then keep working.
  Future<void> refresh() async {
    final places = await _locations.recognised();
    await _presence.savePlaces(places);
    final chosen = nearestFirst(places, await _anchor(), _watcher.maxPlaces);
    if (chosen.length < places.length) {
      _log.info('Watching the ${chosen.length} nearest of ${places.length} places.');
    }
    await _presence.setGeofencesRefused(!await _watcher.watch(chosen));
    await _presence.setPlacesLoadedAt(_clock());
  }

  /// [refresh] when the last one is older than [refreshEvery]; failures are
  /// only logged, as nothing waits for it.
  Future<void> refreshIfDue() async {
    final last = await _presence.placesLoadedAt();
    if (last != null && _clock().difference(last) < refreshEvery) return;
    try {
      await refresh();
    } on Object catch (e) {
      _log.warning('The places could not be refreshed: ${e.runtimeType}');
    }
  }

  /// Where the phone was last seen: the place it is in, the one it left or
  /// the one it entered last. `null` when it knows none.
  Future<GeoPoint?> _anchor() async {
    final id = await _presence.inside() ?? (await _presence.away())?.addressId ?? (await _presence.lastEntered())?.addressId;
    return id == null ? null : _presence.pointOf(id);
  }

  /// [places] closest to [anchor] first, at most [max]. Without an anchor the
  /// order is kept (the server's: workplaces first).
  static List<WatchedPlace> nearestFirst(List<WatchedPlace> places, GeoPoint? anchor, int max) {
    if (places.length <= max) return places;
    if (anchor == null) return places.take(max).toList();
    final sorted = [...places]..sort((a, b) => _metres(anchor, a.point).compareTo(_metres(anchor, b.point)));
    return sorted.take(max).toList();
  }

  /// Distance on the earth's surface (haversine), good enough to rank places.
  static double _metres(GeoPoint a, GeoPoint b) {
    const earthRadius = 6371000.0;
    double rad(double degrees) => degrees * math.pi / 180;
    final dLat = rad(b.latitude - a.latitude);
    final dLng = rad(b.longitude - a.longitude);
    final h = math.pow(math.sin(dLat / 2), 2) + math.cos(rad(a.latitude)) * math.cos(rad(b.latitude)) * math.pow(math.sin(dLng / 2), 2);
    return 2 * earthRadius * math.asin(math.sqrt(h));
  }
}
