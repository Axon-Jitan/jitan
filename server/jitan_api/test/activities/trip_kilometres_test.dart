import 'package:jitan_api/src/activities/activity_repository.dart';
import 'package:jitan_api/src/activities/trip_kilometres.dart';
import 'package:jitan_api/src/locations/location_repository.dart';
import 'package:jitan_api/src/routing/driving_distance.dart';
import 'package:jitan_api/src/time_registration/workplace_clock.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:test/test.dart';

import '../support/fakes.dart';

const _almeco = 1, _client = 2, _other = 3;

/// An activity row; [address] is its place or project (D44).
ActivityRow _row(String type, {int? address, int minute = 0}) =>
    (id: minute, typeName: '${ActivityRepository.typePrefix}$type', at: DateTime.utc(2026, 11, 2, 8, minute), addressId: address);

/// A day started at 08:00 and finished at 08:59, at these places.
List<BoundaryRow> _places({int? start, int? finish}) => [
  (at: DateTime.utc(2026, 11, 2, 8), isStart: true, addressId: start),
  (at: DateTime.utc(2026, 11, 2, 8, 59), isStart: false, addressId: finish),
];

/// 38 km between any two places with a location, except to place 9.
class _Route implements DrivingDistance {
  const _Route();

  @override
  Future<int?> metres(GeoPoint from, GeoPoint to) async => to.latitude == 9 ? null : 38000;
}

Location _place(int id, String name, {bool located = true}) => Location(
  id: id,
  name: name,
  street: 'Street',
  radiusMeters: 50,
  isActive: true,
  point: located ? GeoPoint(latitude: id.toDouble(), longitude: 4) : null,
);

void main() {
  group('a trip in the report: its distance, or why it has none', () {
    final kilometres = TripKilometres(
      activities: const ActivityRepository(),
      locations: const LocationRepository(),
      distance: const _Route(),
      executor: UnusedExecutor(),
      clock: WorkplaceClock('Europe/Brussels'),
    );
    final places = {
      for (final place in [_place(1, 'Workshop'), _place(2, 'Engis'), _place(3, 'Mouscron site', located: false), _place(9, 'Island')]) place.id: place,
    };
    final day = DateTime.utc(2026, 11, 10);

    test('both places located: the normal route', () async {
      final trip = await kilometres.describe(day, (from: 1, to: 2), places);
      expect((trip.fromName, trip.toName, trip.metres, trip.missing), ('Workshop', 'Engis', 38000, null));
      expect(ReportTrip.fromJson(trip.toJson()).metres, 38000);
    });

    test('a place without a location is named, so HR can set it', () async {
      final trip = await kilometres.describe(day, (from: 1, to: 3), places);
      expect((trip.metres, trip.missing, trip.placeName), (null, TripDistanceMissing.noLocation, 'Mouscron site'));
      expect(ReportTrip.fromJson(trip.toJson()).placeName, 'Mouscron site');
    });

    test('a place Jitan does not know: no guess', () async {
      final trip = await kilometres.describe(day, (from: 1, to: null), places);
      expect((trip.fromName, trip.toName, trip.metres, trip.missing), ('Workshop', null, null, TripDistanceMissing.unknownPlace));
    });

    test('no route between two located places', () async {
      final trip = await kilometres.describe(day, (from: 1, to: 9), places);
      expect((trip.metres, trip.missing), (null, TripDistanceMissing.noRoute));
    });
  });

  test('D25: to the client and back are two trips', () {
    final trips = TripKilometres.tripsOf([
      _row('Work', address: _almeco),
      _row('Transport', address: _almeco),
      _row('Client on site', address: _client),
      _row('Transport', address: _client),
      _row('Work', address: _almeco),
    ]);

    expect(trips, [(from: _almeco, to: _client), (from: _client, to: _almeco)]);
  });

  test('a switch by hand: the places come from the activities around it (a client project is its site)', () {
    final trips = TripKilometres.tripsOf([_row('Work', address: _almeco), _row('Transport'), _row('Client on site', address: _client)]);

    expect(trips, [(from: _almeco, to: _client)]);
  });

  test('two transports in a row are one trip', () {
    final trips = TripKilometres.tripsOf([
      _row('Work', address: _almeco),
      _row('Transport'),
      _row('Transport'),
      _row('Client on site', address: _client),
    ]);

    expect(trips, [(from: _almeco, to: _client)]);
  });

  test('the day ends on the way: where it arrives is not known', () {
    expect(TripKilometres.tripsOf([_row('Client on site', address: _client), _row('Transport', address: _client)]), [
      (from: _client, to: null),
    ]);
  });

  test('out and back to one place: where they went is not known', () {
    expect(
      TripKilometres.tripsOf([_row('Client on site', address: _client), _row('Transport'), _row('Client on site', address: _client)]),
      [(from: _client, to: null)],
    );
  });

  test('nothing says where it left from: no guess', () {
    expect(TripKilometres.tripsOf([_row('Transport'), _row('Client on site', address: _client)]), [(from: null, to: _client)]);
  });

  group('a Transport the employee chose carries their project, not where they were (D53)', () {
    test('the day opened on yesterday\'s project at the workplace: it leaves from where the day was started', () {
      final trips = TripKilometres.tripsOf([
        _row('Client in-house', address: _client),
        _row('Transport', address: _client),
        _row('Client on site', address: _client),
      ], _places(start: _almeco));

      expect(trips, [(from: _almeco, to: _client)]);
    });

    test('to another project than the one the day opened on: still from where the day was started', () {
      final trips = TripKilometres.tripsOf([
        _row('Client in-house', address: _client),
        _row('Transport', address: _client),
        _row('Client on site', address: _other),
      ], _places(start: _almeco));

      expect(trips, [(from: _almeco, to: _other)]);
    });

    test('in-house work chosen later in the day is still at the place before it', () {
      final trips = TripKilometres.tripsOf([
        _row('Work', address: _almeco),
        _row('Client in-house', address: _client),
        _row('Transport', address: _client),
        _row('Client on site', address: _client),
      ]);

      expect(trips, [(from: _almeco, to: _client)]);
    });

    test('the trip back with only the finish after it arrives where the day was finished', () {
      final trips = TripKilometres.tripsOf([
        _row('Client on site', address: _client),
        _row('Transport', address: _client),
      ], _places(finish: _almeco));

      expect(trips, [(from: _client, to: _almeco)]);
    });

    test('a whole day by hand: out from the start, back to the finish', () {
      final trips = TripKilometres.tripsOf([
        _row('Client in-house', address: _client),
        _row('Transport', address: _client),
        _row('Client on site', address: _client),
        _row('Transport', address: _client),
      ], _places(start: _almeco, finish: _almeco));

      expect(trips, [(from: _almeco, to: _client), (from: _client, to: _almeco)]);
    });

    test('started and finished by hand, no place: nothing is guessed', () {
      final trips = TripKilometres.tripsOf([
        _row('Client in-house', address: _client),
        _row('Transport', address: _client),
        _row('Client on site', address: _client),
        _row('Transport', address: _client),
      ]);

      expect(trips, [(from: null, to: _client), (from: _client, to: null)]);
    });

    test('finished at the site they were on: no trip back is known', () {
      final trips = TripKilometres.tripsOf([
        _row('Client on site', address: _client),
        _row('Transport', address: _client),
      ], _places(finish: _client));

      expect(trips, [(from: _client, to: null)]);
    });

    test('finished and started again: each part of the day has its own start and finish', () {
      final trips = TripKilometres.tripsOf(
        [
          _row('Client on site', address: _client, minute: 1),
          _row('Transport', address: _client, minute: 10),
          _row('Client in-house', address: _client, minute: 30),
          _row('Transport', address: _client, minute: 40),
          _row('Client on site', address: _client, minute: 50),
        ],
        [
          (at: DateTime.utc(2026, 11, 2, 8), isStart: true, addressId: null),
          (at: DateTime.utc(2026, 11, 2, 8, 20), isStart: false, addressId: _other),
          (at: DateTime.utc(2026, 11, 2, 8, 30), isStart: true, addressId: _almeco),
        ],
      );

      expect(trips, [(from: _client, to: _other), (from: _almeco, to: _client)]);
    });

    test('back to work on the project in-house, then the finish: it arrives where the day was finished', () {
      final trips = TripKilometres.tripsOf([
        _row('Client on site', address: _client, minute: 1),
        _row('Transport', address: _client, minute: 10),
        _row('Client in-house', address: _client, minute: 30),
      ], _places(finish: _almeco));

      expect(trips, [(from: _client, to: _almeco)]);
    });

    test('back in-house, then other work at the workplace: it arrived there', () {
      final trips = TripKilometres.tripsOf([
        _row('Client on site', address: _client, minute: 1),
        _row('Transport', address: _client, minute: 10),
        _row('Client in-house', address: _client, minute: 30),
        _row('Work', address: _almeco, minute: 40),
      ]);

      expect(trips, [(from: _client, to: _almeco)]);
    });

    test('back in-house, then a trip the phone registered: it arrived where that one left', () {
      final trips = TripKilometres.tripsOf([
        _row('Client on site', address: _client, minute: 1),
        _row('Transport', address: _client, minute: 10),
        _row('Client in-house', address: _client, minute: 30),
        _row('Transport', address: _almeco, minute: 40),
        _row('Client on site', address: _other, minute: 50),
      ]);

      expect(trips, [(from: _client, to: _almeco), (from: _almeco, to: _other)]);
    });

    test('back in-house, then Transport by hand again or nothing more: where they were is not known', () {
      final back = [
        _row('Client on site', address: _client, minute: 1),
        _row('Transport', address: _client, minute: 10),
        _row('Client in-house', address: _client, minute: 30),
      ];

      expect(TripKilometres.tripsOf(back), [(from: _client, to: null)]);
      expect(TripKilometres.tripsOf([...back, _row('Transport', address: _client, minute: 40), _row('Client on site', address: _other, minute: 50)]), [
        (from: _client, to: null),
        (from: null, to: _other),
      ]);
    });

    test('the place the phone gave a trip wins over where the day was started', () {
      final trips = TripKilometres.tripsOf([
        _row('Client in-house', address: _client),
        _row('Transport', address: _other),
        _row('Client on site', address: _client),
      ], _places(start: _almeco));

      expect(trips, [(from: _other, to: _client)]);
    });
  });

  test('no transport, no trip', () {
    expect(TripKilometres.tripsOf([_row('Work', address: _almeco)]), isEmpty);
  });
}
