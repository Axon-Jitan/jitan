import 'package:jitan_api/src/auth/permission.dart';
import 'package:jitan_api/src/time_records/time_record_repository.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:test/test.dart';

import '../support/fakes.dart';
import '../support/test_app.dart';

EmployeeSummary _employee(int id, String first, String last, String code) => EmployeeSummary(
  id: id,
  firstName: first,
  lastName: last,
  code: code,
  groups: const [],
  isActive: true,
  isActivated: true,
);

final _disan = _employee(1, 'Disan', 'Ssebowa', 'SBW');
final _kevin = _employee(2, 'Kevin', 'De Vos', 'KDV');
final _pca = _employee(3, 'Pia', 'Claes', 'PCL');

var _id = 0;
RegistrationRow _row(
  int userId,
  String type,
  DateTime at, {
  bool manual = false,
  String? comment,
  bool active = true,
}) => (id: ++_id, userId: userId, typeName: type, at: at, manualEntry: manual, comment: comment, active: active);

/// "Today" is Thursday 22 October 2026, 15:00 in Brussels (UTC+2).
TestApp _app({bool allow = true}) {
  final app = TestApp(devUserId: 9, activeUserIds: {9}, allowPermissions: allow)..now = DateTime.utc(2026, 10, 22, 13);
  app.companies.existingIds = {7, 8};
  app.companies.companies = [company(7, 'Almeco'), company(8, 'PCA')];
  app.employees.byCompany = {
    7: [_disan, _kevin],
    8: [_pca],
  };
  return app;
}

Future<List<TimeRecordDay>> _days(TestApp app, String query) async {
  final response = await app.get('/time-records?$query');
  expect(response.statusCode, 200, reason: query);
  return TimeRecordList.fromJson(await jsonBody(response)).days;
}

void main() {
  test('a complete day: first start and last finish, each with its rounded time, method and correction', () async {
    final app = _app();
    app.timeRecords.rows = [
      _row(1, 'Start – actual – QR', DateTime.utc(2026, 10, 21, 6, 4)),
      _row(1, 'Start – rounded', DateTime.utc(2026, 10, 21, 6, 15)),
      _row(1, 'Finish – actual – Manual', DateTime.utc(2026, 10, 21, 14, 41)),
      _row(1, 'Finish – rounded', DateTime.utc(2026, 10, 21, 14, 30)),
    ];

    final [day] = await _days(app, 'from=2026-10-19&to=2026-10-25&company=7');

    expect((day.employeeId, day.firstName, day.employeeCode, day.date, day.status), (
      1,
      'Disan',
      'SBW',
      DateTime.utc(2026, 10, 21),
      TimeRecordStatus.complete,
    ));
    expect((day.start!.actual, day.start!.rounded, day.start!.method, day.start!.enteredByHand), (
      DateTime.utc(2026, 10, 21, 6, 4),
      DateTime.utc(2026, 10, 21, 6, 15),
      TimeRecordMethod.qr,
      false,
    ));
    expect((day.start!.actualLocal, day.start!.roundedLocal), ('08:04', '08:15'), reason: 'workplace time');
    expect((day.finish!.actual, day.finish!.rounded, day.finish!.method, day.finish!.enteredByHand, day.finish!.reason), (
      DateTime.utc(2026, 10, 21, 14, 41),
      DateTime.utc(2026, 10, 21, 14, 30),
      TimeRecordMethod.manual,
      false,
      null,
    ));
    expect([for (final e in day.events) (e.atLocal, e.kind, e.method)], [
      ('08:04', TimeRecordEventKind.registered, TimeRecordMethod.qr),
      ('16:41', TimeRecordEventKind.registered, TimeRecordMethod.manual),
    ], reason: 'the timeline: every start and finish of the day');
  });

  test('an automatic start the phone said may be faked says so, on the start and in what happened', () async {
    final app = _app();
    final start = _row(2, 'Start – actual – Geofence', DateTime.utc(2026, 10, 22, 9, 19));
    final manual = _row(1, 'Start – actual – Manual', DateTime.utc(2026, 10, 22, 6, 2));
    app.timeRecords.rows = [
      start,
      _row(2, 'Start – rounded', DateTime.utc(2026, 10, 22, 9, 30)),
      manual,
      _row(1, 'Start – rounded', DateTime.utc(2026, 10, 22, 6, 15)),
    ];
    // Only an automatic registration can carry it.
    app.timeRecords.faked = {start.id, manual.id};

    final days = await _days(app, 'companyId=7&from=2026-10-22&to=2026-10-22');

    final kevin = days.singleWhere((d) => d.employeeId == 2);
    expect(kevin.start!.locationMayBeFaked, isTrue);
    expect(kevin.events.single.locationMayBeFaked, isTrue);
    final disan = days.singleWhere((d) => d.employeeId == 1);
    expect(disan.start!.locationMayBeFaked, isFalse);
    expect(disan.events.single.locationMayBeFaked, isFalse);
  });

  test('only a start: working today, missing finish on an earlier day; only a finish: missing start', () async {
    final app = _app();
    app.timeRecords.rows = [
      _row(1, 'Start – actual – Manual', DateTime.utc(2026, 10, 22, 6)),
      _row(1, 'Start – rounded', DateTime.utc(2026, 10, 22, 6)),
      _row(2, 'Start – actual – QR', DateTime.utc(2026, 10, 20, 6)),
      _row(2, 'Start – rounded', DateTime.utc(2026, 10, 20, 6)),
      _row(2, 'Finish – actual – QR', DateTime.utc(2026, 10, 21, 14)),
      _row(2, 'Finish – rounded', DateTime.utc(2026, 10, 21, 14)),
    ];

    final days = await _days(app, 'from=2026-10-19&to=2026-10-25');

    expect([for (final d in days) (d.employeeCode, TimeRecordDay.dateText(d.date), d.status)], [
      ('SBW', '2026-10-22', TimeRecordStatus.working),
      ('KDV', '2026-10-21', TimeRecordStatus.missingStart),
      ('KDV', '2026-10-20', TimeRecordStatus.missingFinish),
    ], reason: 'newest day first');
  });

  test('days are workplace-local: 00:30 in Brussels is the next day, though still the day before in UTC', () async {
    final app = _app();
    app.timeRecords.rows = [_row(1, 'Start – actual – QR', DateTime.utc(2026, 10, 20, 22, 30))];

    final [day] = await _days(app, 'from=2026-10-21&to=2026-10-21');

    expect(TimeRecordDay.dateText(day.date), '2026-10-21');
  });

  test('the period is read from local midnight to local midnight, across the winter-time switch', () async {
    final app = _app();

    await _days(app, 'from=2026-10-19&to=2026-10-25&company=7');

    final (_, from, to) = app.timeRecords.reads.single;
    expect(from, DateTime.utc(2026, 10, 18, 22), reason: '19 October 00:00 at UTC+2');
    expect(to, DateTime.utc(2026, 10, 25, 23), reason: '26 October 00:00 at UTC+1');
  });

  test('with a company: that company only, its right checked; without: every company the viewer may see', () async {
    final app = _app();
    app.timeRecords.rows = [
      _row(1, 'Start – actual – QR', DateTime.utc(2026, 10, 21, 6)),
      _row(3, 'Start – actual – QR', DateTime.utc(2026, 10, 21, 6)),
    ];

    expect([for (final d in await _days(app, 'from=2026-10-21&to=2026-10-21&company=7')) d.employeeCode], ['SBW']);
    expect(app.permissions.checked.last, (9, Permission.viewTimeRegistrations, 7));

    app.permissions.deniedCompanies = {8};
    expect([for (final d in await _days(app, 'from=2026-10-21&to=2026-10-21')) d.employeeCode], ['SBW']);
    app.permissions.deniedCompanies = {};
    expect([for (final d in await _days(app, 'from=2026-10-21&to=2026-10-21')) d.employeeCode], ['PCL', 'SBW'], reason: 'by last name');
  });

  test('403 for a company without the right; 404 for an unknown company', () async {
    expect((await _app(allow: false).get('/time-records?from=2026-10-21&to=2026-10-21&company=7')).statusCode, 403);
    expect((await _app().get('/time-records?from=2026-10-21&to=2026-10-21&company=99')).statusCode, 404);
  });

  test('400 for a missing or malformed date, a reversed or too long period', () async {
    final app = _app();
    for (final query in [
      'to=2026-10-21',
      'from=2026-10-21',
      'from=21-10-2026&to=2026-10-21',
      'from=2026-10-22&to=2026-10-21',
      'from=2025-01-01&to=2026-01-02', // 367 days: longer than a year
    ]) {
      expect((await app.get('/time-records?$query')).statusCode, 400, reason: query);
    }
  });

  test('a whole year fits, as on the Dashboard (2026-12-11)', () async {
    final app = _app();
    expect((await app.get('/time-records?from=2026-01-01&to=2026-10-22')).statusCode, 200);
  });

  group('only in HR’s list, as the Dashboard counts them', () {
    /// Disan and Kevin work Wednesday and Thursday 08:00–16:30, 5 minutes
    /// tolerance both ways.
    TestApp scheduled() {
      final app = _app();
      app.schedules.days = const [(id: 3, name: 'Wednesday'), (id: 4, name: 'Thursday')];
      app.schedules.userSchedules = [
        for (final userId in [1, 2])
          for (final dayId in [3, 4])
            for (final (kind, type) in [(1, 'Work – start'), (2, 'Work – finish')])
              (userId: userId, scheduleId: userId * 100 + dayId * 10 + kind, typeName: type, dayId: dayId, startHour: 8, startMinute: 0, stopHour: 16, stopMinute: 30, marginMinutes: 5),
      ];
      return app;
    }

    List<RegistrationRow> day(int user, int date, (int, int) start, (int, int) finish) => [
      _row(user, 'Start – actual – Manual', DateTime.utc(2026, 10, date, start.$1 - 2, start.$2)),
      _row(user, 'Start – rounded', DateTime.utc(2026, 10, date, start.$1 - 2, start.$2)),
      _row(user, 'Finish – actual – Manual', DateTime.utc(2026, 10, date, finish.$1 - 2, finish.$2)),
      _row(user, 'Finish – rounded', DateTime.utc(2026, 10, date, finish.$1 - 2, finish.$2)),
    ];

    test('a finished day says on time, late or left early', () async {
      final app = scheduled();
      app.timeRecords.rows = [...day(1, 21, (8, 3), (16, 30)), ...day(2, 21, (8, 20), (16, 30))];

      final days = await _days(app, 'from=2026-10-21&to=2026-10-21&company=7');

      expect({for (final d in days) d.employeeCode: d.attendance}, {'SBW': DayAttendance.onTime, 'KDV': DayAttendance.late});
      expect([for (final d in days) '${d.plannedStart} – ${d.plannedFinish}'], everyElement('08:00 – 16:30'), reason: 'the schedule HR sees beside a correction');
    });

    test('a finished day says by how much it was late or left early, beyond the tolerance, and what was planned', () async {
      final app = scheduled();
      app.timeRecords.rows = [...day(1, 21, (8, 5), (16, 25)), ...day(2, 21, (8, 20), (16, 0))];

      final days = await _days(app, 'from=2026-10-21&to=2026-10-21&company=7');

      expect({for (final d in days) d.employeeCode: (d.lateMinutes, d.leftEarlyMinutes)}, {
        'SBW': (null, null), // 5 minutes each way is within the tolerance
        'KDV': (20, 30),
      });
      expect({for (final d in days) d.plannedMinutes}, {510}, reason: '08:00–16:30 without a break');
    });

    test('today: someone scheduled without a registration is "Not started"; someone working is not', () async {
      final app = scheduled();
      app.timeRecords.rows = [
        _row(1, 'Start – actual – Manual', DateTime.utc(2026, 10, 22, 6)),
        _row(1, 'Start – rounded', DateTime.utc(2026, 10, 22, 6)),
      ];

      final days = await _days(app, 'from=2026-10-22&to=2026-10-22&company=7');

      expect({for (final d in days) d.employeeCode: d.status}, {'SBW': TimeRecordStatus.working, 'KDV': TimeRecordStatus.notStarted});
      expect({for (final d in days) d.plannedStart}, {'08:00'});
      expect({for (final d in days) d.workedMinutes}, {null}, reason: 'nothing counts as worked before the day is finished');
    });

    test('a finished day says what it counts as worked', () async {
      final app = scheduled();
      app.timeRecords.rows = day(1, 21, (8, 0), (16, 30));

      final days = await _days(app, 'from=2026-10-21&to=2026-10-21&company=7');

      expect(days.single.workedMinutes, 8 * 60 + 30, reason: '08:00–16:30; this schedule has no break');
    });

    test('an earlier period has no "Not started"', () async {
      final days = await _days(scheduled(), 'from=2026-10-21&to=2026-10-21&company=7');
      expect(days.where((d) => d.status == TimeRecordStatus.notStarted), isEmpty);
    });
  });
}
