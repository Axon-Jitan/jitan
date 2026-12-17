@Tags(['integration'])
library;

import 'dart:convert';

import 'package:jitan_api/src/audit/audit_log_repository.dart';
import 'package:jitan_api/src/database/database.dart';
import 'package:jitan_api/src/http/api_exception.dart';
import 'package:jitan_api/src/temporary_qr/in_memory_temporary_token_store.dart';
import 'package:jitan_api/src/temporary_qr/temporary_qr_service.dart';
import 'package:jitan_api/src/temporary_qr/temporary_qr_tokens.dart';
import 'package:jitan_api/src/terminals/terminal_presence.dart';
import 'package:jitan_api/src/terminals/terminal_repository.dart';
import 'package:jitan_api/src/terminals/terminal_service.dart';
import 'package:jitan_api/src/time_registration/workplace_clock.dart';
import 'package:jitan_api/src/visitors/visit_repository.dart';
import 'package:jitan_api/src/visitors/visit_service.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:test/test.dart';

import '../support/test_database.dart';

/// Visitors on the proposed `tblVisit` (GAP-10): skipped on a database
/// without it.
void main() {
  final skip = TestDatabase.skipReason;
  if (skip != null) {
    test('integration tests', () {}, skip: skip);
    return;
  }

  late Database db;
  late bool tableHere;
  late VisitService visits;
  late TerminalService terminals;
  late TerminalRow reception;
  late TerminalRow van;
  late int hr;
  final devices = <int>[];
  final stamp = DateTime.now().microsecondsSinceEpoch % 100000000;
  final prefix = '[DEV-TEST] $stamp';
  final testNow = DateTime.now().toUtc();
  var counter = 0;

  /// A phone number no other test or run uses.
  String phone() => '0470 ${stamp.toString().padLeft(8, '0')} ${++counter}';

  VisitCheckInRequest arriving(String phone, {String name = 'Sarah Johnson', String host = 'Kevin De Vos', DateTime? at}) =>
      VisitCheckInRequest(name: name, phone: phone, host: host, company: 'Coolair', plate: '1-ABC-234', at: at ?? testNow);

  /// The workplace date [daysBack] days before the test's now, as the website sends it.
  String day([int daysBack = 0]) {
    final local = WorkplaceClock('Europe/Brussels').wallClockOf(testNow);
    return TimeRecordDay.dateText(DateTime(local.year, local.month, local.day - daysBack));
  }

  /// HR's list for today.
  Future<VisitListResponse> today() => visits.list(from: day(), to: day());

  Matcher refusedWith(int status, String code) =>
      throwsA(isA<ApiException>().having((e) => e.statusCode, 'status', status).having((e) => e.code, 'code', code));

  Future<List<Map<String, Object?>>> eventsOf(int visitId) async => [
    for (final row in await db.query(
      'SELECT e.userIDInit, e.deviceID, t.eventTypeName FROM tblEventLog e '
      'LEFT JOIN tblEventLogEventType l ON l.eventLogID = e.eventLogID '
      'LEFT JOIN tblEventType t ON t.eventTypeID = l.eventTypeID WHERE e.visitID = :v ORDER BY e.eventLogID',
      {'v': visitId},
    ))
      {'actor': row.readOptionalInt('userIDInit'), 'device': row.readOptionalInt('deviceID')},
  ];

  Future<TerminalRow> terminal(String name, int type) async {
    final created = await terminals.create(
      hr,
      TerminalRequest(name: '$prefix $name', typeId: type, serialNumber: 'VS$stamp-${++counter}'),
    );
    devices.add(created.id);
    return (await const TerminalRepository().find(db, created.id))!;
  }

  setUpAll(() async {
    db = TestDatabase.connect(maxConnections: 3);
    tableHere = (await db.query(
      "SELECT 1 FROM information_schema.TABLES WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'tblVisit'",
    )).isNotEmpty;
    if (!tableHere) return;
    const repository = TerminalRepository();
    terminals = TerminalService(
      terminals: repository,
      presence: TerminalPresence(),
      temporaryQr: TemporaryQrService(tokens: TemporaryQrTokens.withRandomKey(), store: InMemoryTemporaryTokenStore()),
      audit: const AuditLogRepository(),
      transactions: db,
      executor: db,
      now: () => testNow,
    );
    visits = VisitService(
      visits: const VisitRepository(),
      terminals: repository,
      audit: const AuditLogRepository(),
      transactions: db,
      executor: db,
      clock: WorkplaceClock('Europe/Brussels'),
      now: () => testNow,
    );
    hr = (await db.execute(
      'INSERT INTO tblUser (userName, userSurname, userCode, userActive, userMFD) VALUES (:n, :s, :c, 1, 0)',
      {'n': 'Hanne', 's': prefix, 'c': 'VH$stamp'},
    )).lastInsertId;
    final types = await repository.types(db);
    reception = await terminal('Reception', types.firstWhere((t) => t.name == TerminalRepository.officeTypeName).id);
    van = await terminal('Van', types.firstWhere((t) => t.name == TerminalRepository.vehicleTypeName).id);
  });

  tearDownAll(() async {
    if (tableHere) {
      Future<void> eventsWhere(String condition, Map<String, Object?> values) async {
        await db.execute(
          'DELETE t FROM tblEventLogEventType t JOIN tblEventLog e ON e.eventLogID = t.eventLogID WHERE $condition',
          values,
        );
        await db.execute('DELETE e FROM tblEventLog e WHERE $condition', values);
      }

      for (final id in devices) {
        await eventsWhere('e.visitID IN (SELECT visitID FROM tblVisit WHERE deviceID = :d)', {'d': id});
        await db.execute('DELETE FROM tblVisit WHERE deviceID = :d', {'d': id});
        final kiosks = await db.query('SELECT userID FROM tblUserDevice WHERE deviceID = :d', {'d': id});
        await eventsWhere('e.deviceID = :d', {'d': id});
        await db.execute('DELETE FROM tblUserDevice WHERE deviceID = :d', {'d': id});
        await db.execute('DELETE FROM tblDeviceDeviceType WHERE deviceID = :d', {'d': id});
        for (final kiosk in kiosks) {
          await eventsWhere('e.userIDTarget = :u', {'u': kiosk.readInt('userID')});
          await db.execute('DELETE FROM tblUser WHERE userID = :u', {'u': kiosk.readInt('userID')});
        }
        await db.execute('DELETE FROM tblDevice WHERE deviceID = :d', {'d': id});
      }
      await eventsWhere('e.userIDInit = :u OR e.userIDTarget = :u', {'u': hr});
      await db.execute('DELETE FROM tblUser WHERE userID = :u', {'u': hr});
    }
    await db.close();
  });

  String? notHere() => tableHere ? null : 'tblVisit is not in this database (GAP-10 proposal)';

  test('a visitor checks in: the visit is stored and audited with the tablet, by nobody', () async {
    if (notHere() case final reason?) return markTestSkipped(reason);
    final number = phone();

    final visit = await visits.checkIn(reception, arriving(number));

    expect((visit.name, visit.host, visit.firstName), ('Sarah Johnson', 'Kevin De Vos', 'Sarah'));
    expect(visit.timeLocal, matches(r'^\d\d:\d\d$'));
    final stored = (await const VisitRepository().find(db, visit.id))!;
    expect((stored.phone, stored.company, stored.plate, stored.departure), (number, 'Coolair', '1-ABC-234', null));
    expect(stored.terminalId, reception.id);
    expect(await eventsOf(visit.id), [
      {'actor': null, 'device': reception.id},
    ]);
  });

  test('the same visitor sent twice is one visit', () async {
    if (notHere() case final reason?) return markTestSkipped(reason);
    final number = phone();

    final first = await visits.checkIn(reception, arriving(number));
    final again = await visits.checkIn(reception, arriving(number, name: 'sarah johnson'));

    expect(again.id, first.id);
    expect(await eventsOf(first.id), hasLength(1));
  });

  test('a visit is found again by the phone number, however it is written, and by nothing else', () async {
    if (notHere() case final reason?) return markTestSkipped(reason);
    final number = phone();
    final visit = await visits.checkIn(reception, arriving(number));

    final found = await visits.find(reception, VisitFindRequest(phone: number.replaceAll(' ', '/')));
    final other = await visits.find(reception, VisitFindRequest(phone: phone()));

    expect(found.visits.map((v) => v.id), [visit.id]);
    expect(found.visits.single.toJson().keys, isNot(contains('phone')));
    expect(other.visits, isEmpty);
  });

  test('checking out needs the phone number again; a repeat changes nothing', () async {
    if (notHere() case final reason?) return markTestSkipped(reason);
    final number = phone();
    final visit = await visits.checkIn(reception, arriving(number));

    await expectLater(
      visits.checkOut(reception, VisitCheckOutRequest(visitId: visit.id, phone: phone(), at: testNow)),
      refusedWith(404, ApiErrorCode.notFound),
    );
    final out = await visits.checkOut(reception, VisitCheckOutRequest(visitId: visit.id, phone: number, at: testNow));
    await visits.checkOut(reception, VisitCheckOutRequest(visitId: visit.id, phone: number, at: testNow));

    expect(out.name, 'Sarah Johnson');
    expect((await const VisitRepository().find(db, visit.id))!.departure, isNotNull);
    expect(await eventsOf(visit.id), hasLength(2), reason: 'in and out, once each');
    expect((await visits.find(reception, VisitFindRequest(phone: number))).visits, isEmpty);
  });

  test('HR sees who is inside and checks out someone who forgot, under their own name', () async {
    if (notHere() case final reason?) return markTestSkipped(reason);
    final number = phone();
    final visit = await visits.checkIn(reception, arriving(number));

    final list = await today();
    final listed = list.inside.firstWhere((v) => v.id == visit.id);
    expect(list.visits.map((v) => v.id), contains(visit.id), reason: 'inside, and a visit of today');
    final left = await visits.checkOutByHr(hr, visit.id);
    await visits.checkOutByHr(hr, visit.id);
    final after = await today();
    expect(after.inside.map((v) => v.id), isNot(contains(visit.id)));
    expect(after.visits.firstWhere((v) => v.id == visit.id).isHere, isFalse);

    expect((listed.isHere, listed.isToday, listed.phone, listed.terminalName), (true, true, number, reception.name));
    expect(left.isHere, isFalse);
    expect(left.departureLocal, matches(r'^\d\d:\d\d$'));
    expect((await eventsOf(visit.id)).last, {'actor': hr, 'device': null});
    expect(await eventsOf(visit.id), hasLength(2));
    await expectLater(visits.checkOutByHr(hr, 2000000000), refusedWith(404, ApiErrorCode.notFound));
  });

  test('a photo is kept for HR a week from arrival, then cleared; the visit stays', () async {
    if (notHere() case final reason?) return markTestSkipped(reason);
    final face = base64Encode([0xFF, 0xD8, 0xFF, 0xE0, ...List.filled(64, 7)]);
    final number = phone();
    final visit = await visits.checkIn(
      reception,
      VisitCheckInRequest(name: 'Sarah Johnson', phone: number, host: 'Kevin De Vos', photo: face, at: testNow),
    );
    final without = await visits.checkIn(reception, arriving(phone()));

    expect((await today()).visits.firstWhere((v) => v.id == visit.id).hasPhoto, isTrue);
    expect((await today()).visits.firstWhere((v) => v.id == without.id).hasPhoto, isFalse);
    expect((await visits.photo(visit.id)).photo, face);
    await expectLater(visits.photo(without.id), refusedWith(404, ApiErrorCode.notFound));

    // Eight days ago, with a photo: past the week.
    final old = await db.transaction(
      (tx) => const VisitRepository().insert(tx, (
        name: 'Old visitor',
        phone: phone(),
        host: 'Kevin De Vos',
        company: null,
        plate: null,
        photo: face,
        arrival: testNow.subtract(const Duration(days: 8)),
        terminalId: reception.id,
      )),
    );
    await expectLater(visits.photo(old), refusedWith(404, ApiErrorCode.notFound), reason: 'never shown after a week');

    expect(await visits.clearOldPhotos(), greaterThanOrEqualTo(1));

    final cleared = await db.query('SELECT visitPhoto FROM tblVisit WHERE visitID = :v', {'v': old});
    expect(cleared.single.readOptionalString('visitPhoto'), isNull);
    expect(await const VisitRepository().find(db, old), isNotNull, reason: 'the visit itself stays');
    expect((await visits.photo(visit.id)).photo, face, reason: 'a photo within the week stays');
  });

  test('HR removes a photo at the visitor’s request, under their own name; the visit stays', () async {
    if (notHere() case final reason?) return markTestSkipped(reason);
    final face = base64Encode([0xFF, 0xD8, 0xFF, 0xE0, 5, 6]);
    final visit = await visits.checkIn(
      reception,
      VisitCheckInRequest(name: 'Sarah Johnson', phone: phone(), host: 'Kevin De Vos', photo: face, at: testNow),
    );

    final after = await visits.removePhoto(hr, visit.id);
    final again = await visits.removePhoto(hr, visit.id);

    expect((after.hasPhoto, again.hasPhoto, after.isHere), (false, false, true));
    await expectLater(visits.photo(visit.id), refusedWith(404, ApiErrorCode.notFound));
    expect(await eventsOf(visit.id), [
      {'actor': null, 'device': reception.id},
      {'actor': hr, 'device': null},
    ], reason: 'the check-in, then one removal: a repeat is not audited again');
    await expectLater(visits.removePhoto(hr, 2000000000), refusedWith(404, ApiErrorCode.notFound));
  });

  test('HR lists the visits of a period, and everyone inside whenever they came', () async {
    if (notHere() case final reason?) return markTestSkipped(reason);
    final earlier = await db.transaction(
      (tx) => const VisitRepository().insert(tx, (
        name: 'Visitor of three days ago',
        phone: phone(),
        host: 'Kevin De Vos',
        company: null,
        plate: null,
        photo: null,
        arrival: testNow.subtract(const Duration(days: 3)),
        terminalId: reception.id,
      )),
    );

    final now = await today();
    expect(now.visits.map((v) => v.id), isNot(contains(earlier)), reason: 'not a visit of today');
    expect(now.inside.firstWhere((v) => v.id == earlier).isToday, isFalse, reason: 'but still inside');

    final then = await visits.list(from: day(3), to: day(3));
    expect(then.visits.map((v) => v.id), contains(earlier));
    expect((await visits.list(from: day(7), to: day())).visits.map((v) => v.id), contains(earlier));
    expect((await visits.list(from: day(2), to: day())).visits.map((v) => v.id), isNot(contains(earlier)));

    Matcher invalid(String field) => throwsA(isA<ApiException>().having((e) => e.field, 'field', field));
    await expectLater(visits.list(from: null, to: day()), invalid('from'));
    await expectLater(visits.list(from: day(), to: '2026-02-31'), invalid('to'));
    await expectLater(visits.list(from: day(), to: day(1)), invalid('to'));
    await expectLater(visits.list(from: "2026-01-01' OR 1=1 --", to: day()), invalid('from'));
    await visits.checkOutByHr(hr, earlier);
  });

  test('a photo must be a JPEG of at most 300 KB', () async {
    if (notHere() case final reason?) return markTestSkipped(reason);
    Matcher invalidPhoto() => throwsA(isA<ApiException>().having((e) => e.field, 'field', 'photo'));
    VisitCheckInRequest withPhoto(String photo) =>
        VisitCheckInRequest(name: 'Sarah Johnson', phone: phone(), host: 'Kevin', photo: photo, at: testNow);

    await expectLater(visits.checkIn(reception, withPhoto('not base64!')), invalidPhoto());
    await expectLater(visits.checkIn(reception, withPhoto(base64Encode([0x89, 0x50, 0x4E, 0x47]))), invalidPhoto());
    await expectLater(
      visits.checkIn(reception, withPhoto(base64Encode([0xFF, 0xD8, 0xFF, ...List.filled(VisitRules.maxPhotoBytes, 1)]))),
      invalidPhoto(),
    );
  });

  test('visitors check in at every terminal that is switched on', () async {
    if (notHere() case final reason?) return markTestSkipped(reason);
    expect(VisitService.offeredAt(reception), isTrue);
    expect(VisitService.offeredAt(van), isTrue);
    final inVan = await visits.checkIn(van, arriving(phone()));
    expect(inVan.name, 'Sarah Johnson');

    await terminals.setActive(hr, reception.id, active: false);
    final off = (await const TerminalRepository().find(db, reception.id))!;
    await expectLater(visits.checkIn(off, arriving(phone())), refusedWith(409, ApiErrorCode.terminalOff));
    await terminals.setActive(hr, reception.id, active: true);
  });

  test('details are checked, and hostile text is only text', () async {
    if (notHere() case final reason?) return markTestSkipped(reason);
    Matcher invalid(String field) => throwsA(isA<ApiException>().having((e) => e.field, 'field', field));

    await expectLater(visits.checkIn(reception, arriving(phone(), name: ' ')), invalid('name'));
    await expectLater(visits.checkIn(reception, arriving(phone(), host: 'x' * 101)), invalid('host'));
    await expectLater(visits.checkIn(reception, arriving('12345')), invalid('phone'));
    await expectLater(visits.checkIn(reception, arriving("0470'; DROP TABLE tblVisit; --")), invalid('phone'));
    await expectLater(
      visits.checkIn(reception, arriving(phone(), at: testNow.subtract(const Duration(hours: 1)))),
      invalid('at'),
    );

    const hostile = "Robert'); DROP TABLE tblVisit; --";
    final visit = await visits.checkIn(reception, arriving(phone(), name: hostile, host: '" OR 1=1 --'));

    final stored = (await const VisitRepository().find(db, visit.id))!;
    expect((stored.name, stored.host), (hostile, '" OR 1=1 --'));
  });
}
