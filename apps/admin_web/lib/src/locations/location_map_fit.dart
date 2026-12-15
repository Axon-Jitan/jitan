import 'dart:math' as math;
import 'dart:ui';

/// How far the map zooms so a location's whole area shows.
///
/// A web map shows `156543.03392 × cos(latitude) / 2^zoom` metres in one
/// pixel, so one fixed zoom cuts a wide area: at zoom 17 in Belgium 200 m is
/// 265 pixels, more than half the map.
abstract final class LocationMapFit {
  /// Metres in one pixel at zoom 0 on the equator (256-pixel tiles).
  static const _metersPerPixelAtZoom0 = 156543.03392;

  /// Kept free around the area, so its line never touches the map's edge.
  static const margin = 28.0;

  /// Never closer than this: a small area still shows its street.
  static const maxZoom = 18.0;
  static const minZoom = 3.0;

  static double metersPerPixel(double latitude, double zoom) =>
      _metersPerPixelAtZoom0 * math.cos(latitude * math.pi / 180) / math.pow(2, zoom);

  /// The closest zoom at which a circle of [radiusMeters] around [latitude]
  /// fits a map of [size], with [margin] around it.
  static double zoomFor({required double latitude, required int radiusMeters, required Size size}) {
    final room = size.shortestSide / 2 - margin;
    if (room <= 0 || radiusMeters <= 0) return maxZoom;
    final perPixel = radiusMeters / room;
    final zoom = math.log(_metersPerPixelAtZoom0 * math.cos(latitude * math.pi / 180) / perPixel) / math.ln2;
    return zoom.clamp(minZoom, maxZoom);
  }
}
