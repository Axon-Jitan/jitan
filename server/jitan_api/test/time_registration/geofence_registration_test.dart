import 'dart:convert';

import 'package:jitan_api/src/audit/audit_event.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:test/test.dart';

import '../support/test_app.dart';

const _path = '/me/time-registrations';

const _office = LocationRequest(
  name: 'Almeco office',
  street: 'Rue du Progrès',
  point: GeoPoint(latitude: 50.7, longitude: 3.2),
  radiusMeters: 50,
);

/// Thursday 22 October 2026: Brussels is UTC+2.
Future<TestApp> _app() async {
  final app = TestApp(devUserId: 9, activeUserIds: {9})..now = DateTime.utc(2026, 10, 22, 18);
  await app.locations.insert(app.unusedExecutor, _office);
  return app;
}

String _body({
  String boundary = 'start',
  String at = '2026-10-22T06:04:00Z',
  String entry = 'now',
  Object? addressId = 1,
  String method = 'geofence',
}) => jsonEncode({'boundary': boundary, 'method': method, 'entry': entry, 'at': at, 'addressId': addressId});

Future<Map<String, Object?>> _error(TestApp app, String body) async {
  final response = await app.post(_path, body);
  return {'status': response.statusCode, ...(await jsonBody(response))['error']! as Map<String, Object?>};
}

void main() {
  test('an arrival is stored as actual and rounded, at that location, not as a manual entry', () async {
    final app = await _app();

    final response = await app.post(_path, _body());

    expect(response.statusCode, 201);
    final rows = app.timeRegistrationWrites.rows;
    expect(rows.map((r) => r.typeId), [2, 8], reason: 'Start – actual – Geofence, Start – rounded');
    expect(rows.map((r) => r.addressId), [1, 1]);
    expect(rows.first.manualEntry, false);
  });

  test('a phone can’t claim a terminal scan', () async {
    final app = await _app();

    final refused = await _error(app, _body(method: 'qr'));

    expect((refused['status'], refused['field']), (400, 'method'));
    expect(app.timeRegistrationWrites.rows, isEmpty);
  });

  test('a day with no schedule starts too (D33)', () async {
    final app = await _app();

    expect((await app.post(_path, _body())).statusCode, 201);
  });

  test('back from a short exit: no second start, the running one comes back (D32)', () async {
    final app = await _app();
    await app.post(_path, _body());

    final back = await app.post(_path, _body(at: '2026-10-22T10:30:00Z'));

    expect(back.statusCode, 200);
    expect(RegisteredTime.fromJson(await jsonBody(back)).actualAt, DateTime.utc(2026, 10, 22, 6, 4));
    expect(app.timeRegistrationWrites.rows, hasLength(2));
  });

  test('a manual start counts as running as well', () async {
    final app = await _app();
    app.now = DateTime.utc(2026, 10, 22, 6, 5); // tapped as it happened (review H1)
    await app.post(_path, _body(method: 'manual', addressId: null));
    app.now = DateTime.utc(2026, 10, 22, 18);

    expect((await app.post(_path, _body(at: '2026-10-22T07:00:00Z'))).statusCode, 200);
  });

  test('a second Start work tap while the day runs adds nothing (geofencing review, 2026-12-22)', () async {
    final app = await _app();
    app.now = DateTime.utc(2026, 10, 22, 6, 5);
    final first = await app.post(_path, _body(method: 'manual', addressId: null));
    app.now = DateTime.utc(2026, 10, 22, 6, 6);

    final again = await app.post(_path, _body(method: 'manual', addressId: null, at: '2026-10-22T06:06:00Z'));

    expect(first.statusCode, 201);
    expect(again.statusCode, 200);
    expect(RegisteredTime.fromJson(await jsonBody(again)).actualAt, DateTime.utc(2026, 10, 22, 6, 4));
    expect(app.timeRegistrationWrites.rows, hasLength(2));
  });

  test('a Start work tap after an automatic start adds nothing', () async {
    final app = await _app();
    await app.post(_path, _body());
    app.now = DateTime.utc(2026, 10, 22, 7);

    expect((await app.post(_path, _body(method: 'manual', addressId: null, at: '2026-10-22T07:00:00Z'))).statusCode, 200);
    expect(app.timeRegistrationWrites.rows, hasLength(2));
  });

  test('a second Finish work tap adds nothing; a start after a finish still counts', () async {
    final app = await _app();
    await app.post(_path, _body());
    app.now = DateTime.utc(2026, 10, 22, 14, 31);
    await app.post(_path, _body(method: 'manual', addressId: null, boundary: 'finish', at: '2026-10-22T14:30:00Z'));
    app.now = DateTime.utc(2026, 10, 22, 14, 32);

    final again = await app.post(_path, _body(method: 'manual', addressId: null, boundary: 'finish', at: '2026-10-22T14:32:00Z'));

    expect(again.statusCode, 200);
    expect(app.timeRegistrationWrites.rows, hasLength(4));
  });

  test('after a finish, an arrival starts again', () async {
    final app = await _app();
    await app.post(_path, _body());
    await app.post(_path, _body(boundary: 'finish', at: '2026-10-22T14:30:00Z'));

    expect((await app.post(_path, _body(at: '2026-10-22T16:00:00Z'))).statusCode, 201);
  });

  test('yesterday\'s open day does not swallow today\'s arrival', () async {
    final app = await _app();
    await app.post(_path, _body(at: '2026-10-21T06:00:00Z'));

    expect((await app.post(_path, _body())).statusCode, 201);
  });

  group('a location the phone says may be faked (2026-12-22)', () {
    test('is stored as usual, with one more audit event on the same registration', () async {
      final app = await _app();
      final body = jsonDecode(_body()) as Map<String, Object?>;

      final response = await app.post(_path, jsonEncode({...body, 'locationFaked': true}));

      expect(response.statusCode, 201);
      expect(app.timeRegistrationWrites.rows, hasLength(2));
      expect(app.audit.events.map((e) => e.type), [AuditEventType.timeRegistered, AuditEventType.timeLocationMayBeFaked]);
      final faked = app.audit.events.last;
      expect(faked.references[EventLogReference.timeReg], app.audit.events.first.references[EventLogReference.timeReg]);
      expect(faked.references[EventLogReference.address], 1);
    });

    test('without the flag, or on a manual tap, nothing more is written', () async {
      final app = await _app()
        ..now = DateTime.utc(2026, 10, 22, 14);
      await app.post(_path, _body());
      final manual = jsonDecode(_body(method: 'manual', boundary: 'finish', at: '2026-10-22T14:00:00Z', addressId: null)) as Map<String, Object?>;
      final response = await app.post(_path, jsonEncode({...manual, 'locationFaked': true}));

      expect(response.statusCode, 201, reason: await response.readAsString());

      expect(app.audit.events.map((e) => e.type), [AuditEventType.timeRegistered, AuditEventType.timeRegistered]);
    });

    test('a retry adds no second event', () async {
      final app = await _app();
      final body = jsonEncode({...jsonDecode(_body()) as Map<String, Object?>, 'locationFaked': true});
      await app.post(_path, body);

      expect((await app.post(_path, body)).statusCode, 200);
      expect(app.audit.events.where((e) => e.type == AuditEventType.timeLocationMayBeFaked), hasLength(1));
    });
  });

  test('the same event sent twice is stored once', () async {
    final app = await _app();
    await app.post(_path, _body());

    expect((await app.post(_path, _body())).statusCode, 200);
    expect(app.timeRegistrationWrites.rows, hasLength(2));
  });

  for (final (what, addressId) in [('no location', null), ('an unknown location', 99)]) {
    test('$what → 400 on addressId', () async {
      final app = await _app();

      final error = await _error(app, _body(addressId: addressId));

      expect(error, containsPair('status', 400));
      expect(error, containsPair('field', 'addressId'));
    });
  }

  test('an inactive location → 400 on addressId', () async {
    final app = await _app();
    await app.locations.setActive(app.unusedExecutor, 1, active: false);

    expect(await _error(app, _body()), containsPair('field', 'addressId'));
  });

  test('a detected time can only be sent as it happened', () async {
    final app = await _app();

    expect(await _error(app, _body(entry: 'first_day')), containsPair('field', 'entry'));
  });

  group('GET /me/locations', () {
    test('active locations with a pin only', () async {
      final app = await _app();
      await app.locations.insert(app.unusedExecutor, const LocationRequest(
        name: 'Old depot',
        street: 'Kaai',
        point: GeoPoint(latitude: 50, longitude: 3),
        radiusMeters: 75,
      ));
      await app.locations.setActive(app.unusedExecutor, 2, active: false);

      final body = await jsonBody(await app.get('/me/locations'));

      expect(WatchedPlaceListResponse.fromJson(body).places.map((l) => l.name), ['Almeco office']);
    });

    test('only what the phone needs: no street, number or city (geofencing review, 2026-12-22)', () async {
      final app = await _app();

      final body = await jsonBody(await app.get('/me/locations'));

      final place = (body['locations']! as List<Object?>).single! as Map<String, Object?>;
      expect(place.keys, unorderedEquals(['id', 'name', 'point', 'radiusMeters']));
    });

    test('needs no HR permission: every employee\'s phone reads it', () async {
      final app = TestApp(allowPermissions: false);

      expect((await app.get('/me/locations')).statusCode, 200);
    });

    test('a session is required', () async {
      final app = TestApp(devUserId: null);

      expect((await app.get('/me/locations')).statusCode, 401);
    });
  });

  test('a detected time may be up to 24 hours old, not older (review H1)', () async {
    final app = await _app();
    app.now = DateTime.utc(2026, 10, 23, 6, 4);

    expect((await app.post(_path, _body(at: '2026-10-22T06:04:00Z'))).statusCode, 201, reason: 'exactly 24 hours');
    final error = await _error(app, _body(boundary: 'finish', at: '2026-10-22T06:03:59Z'));
    expect(error, containsPair('status', 400));
    expect(error, containsPair('field', 'at'));
  });
}
