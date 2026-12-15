import 'dart:ui';

import 'package:admin_web/src/locations/location_map_fit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jitan_models/jitan_models.dart';

void main() {
  /// The area's radius on the map, in pixels.
  double radiusOnMap(double latitude, int meters, Size size) {
    final zoom = LocationMapFit.zoomFor(latitude: latitude, radiusMeters: meters, size: size);
    return meters / LocationMapFit.metersPerPixel(latitude, zoom);
  }

  test('one fixed zoom cut the widest area: 200 m at zoom 17 is wider than the map', () {
    expect(200 / LocationMapFit.metersPerPixel(50.88, 17), greaterThan(150), reason: 'half of a 300-high map');
  });

  for (final size in const [Size(496, 300), Size(496, 200), Size(350, 200), Size(496, 480), Size(900, 700)]) {
    for (final latitude in const [50.88, 0.0, 64.1]) {
      test('every area is whole on a $size map at latitude $latitude', () {
        for (var meters = LocationRequest.minRadiusMeters; meters <= LocationRequest.maxRadiusMeters; meters += 5) {
          final radius = radiusOnMap(latitude, meters, size);
          expect(
            radius,
            lessThanOrEqualTo(size.shortestSide / 2 - LocationMapFit.margin + 0.001),
            reason: '$meters m stays inside, with the margin',
          );
        }
      });
    }
  }

  test('the widest area uses the room it has', () {
    const size = Size(496, 300);
    final radius = radiusOnMap(50.88, LocationRequest.maxRadiusMeters, size);
    expect(radius, closeTo(size.shortestSide / 2 - LocationMapFit.margin, 0.01));
  });

  test('a small area is not zoomed in past the streets, and a map with no room stays calm', () {
    expect(
      LocationMapFit.zoomFor(latitude: 50.88, radiusMeters: 5, size: const Size(900, 700)),
      LocationMapFit.maxZoom,
    );
    expect(LocationMapFit.zoomFor(latitude: 50.88, radiusMeters: 100, size: Size.zero), LocationMapFit.maxZoom);
  });
}
