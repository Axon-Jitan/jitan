import 'package:jitan_api/src/auth/permission.dart';
import 'package:jitan_api/src/time_records/time_record_repository.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:test/test.dart';

import '../support/fakes.dart';
import '../support/test_app.dart';

var _id = 0;
RegistrationRow _row(int userId, String type, DateTime at, {bool manual = false, String? comment}) =>
    (id: ++_id, userId: userId, typeName: type, at: at, manualEntry: manual, comment: comment, active: true);

EmployeeSummary _employee(int id, String code, {bool activated = true, bool active = true}) => EmployeeSummary(
  id: id,
  firstName: 'First',
  lastName: code,
  code: code,
  groups: const [],
  isActive: active,
  isActivated: activated,
);

/// Local time in Brussels (UTC+2 before 25 October).
DateTime _at(int date, int hour, [int minute = 0]) => DateTime.utc(2026, 10, date, hour - 2, minute);

List<RegistrationRow> _start(int user, int date, int hour, [int minute = 0]) => [
  _row(user, 'Start – actual – Manual', _at(date, hour, minute)),
  _row(user, 'Start – rounded', _at(date, hour, minute)),
];

List<RegistrationRow> _finish(int user, int date, int hour, [int minute = 0]) => [
  _row(user, 'Finish – actual – Manual', _at(date, hour, minute)),
  _row(user, 'Finish – rounded', _at(date, hour, minute)),
];

/// Employees 11, 12 and 13 work Monday and Thursday 08:00–16:30, 30-minute
/// break, 5 minutes tolerance both ways. "Now" is Thursday 22 October, 13:00.
TestApp _app() {
  final app = TestApp()..now = _at(22, 13);
  app.companies.existingIds = {7};
  app.companies.companies = [company(7, 'Almeco', employees: 3)];
  app.employees.byCompany = {
    7: [_employee(11, 'AAA'), _employee(12, 'BBB'), _employee(13, 'CCC', activated: false)],
  };
  app.schedules.days = const [(id: 1, name: 'Monday'), (id: 4, name: 'Thursday')];
  app.schedules.userSchedules = [
    for (final userId in [11, 12, 13])
      for (final dayId in [1, 4])
        for (final (kind, type, sh, sm, eh, em, margin) in [
          (1, 'Work – start', 8, 0, 16, 30, 5),
          (2, 'Work – finish', 8, 0, 16, 30, 5),
          (3, 'Break', 12, 0, 12, 30, 0),
        ])
          (userId: userId, scheduleId: userId * 100 + dayId * 10 + kind, typeName: type, dayId: dayId, startHour: sh, startMinute: sm, stopHour: eh, stopMinute: em, marginMinutes: margin),
  ];
  return app;
}

Future<Dashboard> _dashboard(TestApp app, {String from = '2026-10-19', String to = '2026-10-22'}) async {
  final response = await app.get('/dashboard?from=$from&to=$to');
  expect(response.statusCode, 200);
  return Dashboard.fromJson(await jsonBody(response));
}

void main() {
  test('today: working, finished and not started, whatever the period', () async {
    final app = _app();
    app.timeRecords.rows = [..._start(11, 22, 8), ..._start(12, 22, 7), ..._finish(12, 22, 12)];

    final d = await _dashboard(app, from: '2026-10-05', to: '2026-10-06');

    expect((d.working, d.finished, d.notStarted), (1, 1, 1));
    expect(d.scheduled, 3);
  });

  test('today\'s people: not started first, then working, then finished, with their times', () async {
    final app = _app();
    app.timeRecords.rows = [..._start(11, 22, 8, 3), ..._start(12, 22, 7), ..._finish(12, 22, 12)];

    final d = await _dashboard(app);

    expect(d.people.map((p) => (p.code, p.status, p.plannedStart, p.start, p.finish)), [
      ('CCC', DashboardPersonStatus.notStarted, '08:00', null, null),
      ('AAA', DashboardPersonStatus.working, '08:00', '08:03', null),
      ('BBB', DashboardPersonStatus.finished, '08:00', '07:00', '12:00'),
    ]);
    expect(d.people.first.lastName, 'CCC');
  });

  test('today\'s people: at most ${Dashboard.peopleShown}, the counts still everyone', () async {
    final app = _app();
    final ids = [for (var i = 0; i < Dashboard.peopleShown + 3; i++) 30 + i];
    app.employees.byCompany = {
      7: [for (final id in ids) _employee(id, 'E$id')],
    };
    app.schedules.userSchedules = [
      for (final userId in ids)
        for (final (kind, type) in [(1, 'Work – start'), (2, 'Work – finish')])
          (userId: userId, scheduleId: userId * 100 + 40 + kind, typeName: type, dayId: 4, startHour: 8, startMinute: 0, stopHour: 16, stopMinute: 30, marginMinutes: 5),
    ];

    final d = await _dashboard(app);

    expect(d.notStarted, ids.length);
    expect(d.people, hasLength(Dashboard.peopleShown));
  });

  test('birthdays: the next 7 days, soonest first; whose birthday it is comes first today', () async {
    final app = _app();
    app.timeRecords.rows = [..._start(11, 22, 8)];
    app.birthdays.birthdays.addAll({
      12: Birthday.of(25, 10)!, // Sunday
      13: Birthday.of(22, 10)!, // today
      11: Birthday.of(28, 10)!, // the 7th day
    });
    final d = await _dashboard(app);
    expect(d.birthdays.map((b) => (b.code, TimeRecordDay.dateText(b.date))), [
      ('CCC', '2026-10-22'),
      ('BBB', '2026-10-25'),
      ('AAA', '2026-10-28'),
    ]);
    expect(d.people.map((p) => (p.code, p.birthdayToday)), [('CCC', true), ('BBB', false), ('AAA', false)]);

    app.birthdays.birthdays[11] = Birthday.of(29, 10)!;
    expect((await _dashboard(app)).birthdays.map((b) => b.code), ['CCC', 'BBB'], reason: 'the 8th day is next week');
  });

  test('birthdays: 29 February falls on 28 February in a year without one, and the year turns', () async {
    final app = _app()..now = DateTime.utc(2027, 2, 26, 10);
    app.birthdays.birthdays.addAll({11: Birthday.of(29, 2)!, 12: Birthday.of(1, 3)!});
    expect((await _dashboard(app, from: '2027-02-26', to: '2027-02-26')).birthdays.map((b) => (b.code, TimeRecordDay.dateText(b.date))), [
      ('AAA', '2027-02-28'),
      ('BBB', '2027-03-01'),
    ]);

    final december = _app()..now = DateTime.utc(2026, 12, 30, 10);
    december.birthdays.birthdays[11] = Birthday.of(2, 1)!;
    expect((await _dashboard(december, from: '2026-12-30', to: '2026-12-30')).birthdays.map((b) => TimeRecordDay.dateText(b.date)), ['2027-01-02']);
  });

  test('today\'s people: nobody on a day off, and never a deactivated employee', () async {
    final app = _app()..now = _at(23, 10);
    expect((await _dashboard(app)).people, isEmpty, reason: 'nobody is scheduled on Friday');

    final thursday = _app();
    thursday.employees.byCompany = {
      7: [_employee(11, 'AAA'), _employee(12, 'BBB', active: false)],
    };
    expect((await _dashboard(thursday)).people.map((p) => p.code), ['AAA']);
  });

  test('the period\'s people: hours worked of planned, furthest under first', () async {
    final app = _app();
    app.timeRecords.rows = [..._start(11, 19, 8), ..._finish(11, 19, 16, 30), ..._start(12, 19, 8), ..._finish(12, 19, 12)];

    final d = await _dashboard(app, from: '2026-10-19', to: '2026-10-21');

    final list = d.periodPeople!;
    expect(list.map((p) => p.code), ['CCC', 'BBB', 'AAA']);
    expect((list.first.registeredMinutes, list.first.plannedMinutes), (0, 480));
    expect((list.last.registeredMinutes, list.last.plannedMinutes), (480, 480));
    expect(d.people, hasLength(3), reason: 'today is still there for the ring');
  });

  test('the period\'s people: none when the period is today, never a deactivated employee', () async {
    final app = _app();
    expect((await _dashboard(app, from: '2026-10-22', to: '2026-10-22')).periodPeople, isNull);

    app.employees.byCompany = {
      7: [_employee(11, 'AAA'), _employee(12, 'BBB', active: false)],
    };
    final d = await _dashboard(app, from: '2026-10-19', to: '2026-10-21');
    expect(d.periodPeople!.map((p) => p.code), ['AAA']);
  });

  test('a day off is not "not started"', () async {
    final app = _app()..now = _at(23, 10);

    final d = await _dashboard(app);

    expect(d.notStarted, 0, reason: 'nobody is scheduled on Friday');
  });

  test('totals: each employee once, set-up counted', () async {
    final app = _app();
    app.companies.existingIds = {7, 8};
    app.companies.companies = [company(7, 'Almeco', employees: 3), company(8, 'PCA', employees: 1)];
    app.employees.byCompany = {...app.employees.byCompany, 8: [_employee(11, 'AAA')]};

    final d = await _dashboard(app);

    expect((d.employees, d.employeesSetUp, d.employeesNotSetUp), (3, 2, 1));
  });

  test('an inactive company and a deactivated employee are not in the totals or today', () async {
    final app = _app();
    app.companies.existingIds = {7, 8};
    app.companies.companies = [company(7, 'Almeco', employees: 3), company(8, 'PCA', employees: 1, active: false)];
    app.employees.byCompany = {
      7: [_employee(11, 'AAA'), _employee(12, 'BBB', active: false)],
      8: [_employee(21, 'OCO')],
    };

    final d = await _dashboard(app);

    expect((d.employees, d.notStarted), (1, 1));
  });

  test('hours: only up to today, each day with its plan; a running day counts so far', () async {
    final app = _app();
    app.timeRecords.rows = [..._start(11, 19, 8), ..._finish(11, 19, 16, 30), ..._start(11, 22, 8)];

    final d = await _dashboard(app, from: '2026-10-19', to: '2026-10-25');

    // Monday 8h; today (Thursday, now 13:00) 08:00–13:00 without the break.
    expect(d.registeredMinutes, 480 + 5 * 60 - 30);
    expect(d.plannedMinutes, 6 * 480, reason: 'three employees, Monday and Thursday, none of the days to come');
    expect(d.buckets.first.registeredMinutes, 480);
    expect(d.buckets, hasLength(7));
    expect(d.bucketSize, DashboardBucketSize.day);
  });

  test('travel: next to the worked hours and never part of them (D46)', () async {
    final app = _app();
    app.timeRecords.rows = [
      ..._start(11, 19, 8),
      _row(11, 'Activity – Transport', _at(19, 8, 10)),
      _row(11, 'Activity – Client on site', _at(19, 9)),
      ..._finish(11, 19, 16, 30),
    ];

    final d = await _dashboard(app, from: '2026-10-19', to: '2026-10-25');

    expect(d.travelMinutes, 50);
    expect(d.registeredMinutes, 480 - 50, reason: 'worked leaves travel out, as in Reports');
  });

  group('days to review', () {
    Future<Dashboard> withDay(List<RegistrationRow> rows) async {
      final app = _app();
      app.timeRecords.rows = rows;
      return _dashboard(app, from: '2026-10-19', to: '2026-10-19');
    }

    test('a complete day is not to review', () async {
      final d = await withDay([..._start(11, 19, 8), ..._finish(11, 19, 16, 30)]);

      expect(d.toReview, 0);
    });

    test('a missing finish is to review, like Reports', () async {
      final d = await withDay(_start(11, 19, 8));

      expect(d.toReview, 1);
    });
  });

  test('corrections waiting count whatever the period', () async {
    final app = _app();
    app.timeRecords.rows = [
      ..._start(11, 19, 8),
      _row(11, 'Finish – actual – Manual', _at(19, 16), manual: true, comment: 'Forgot'),
    ];

    final d = await _dashboard(app, from: '2026-10-05', to: '2026-10-06');

    expect(d.correctionsWaiting, 1);
  });

  group('long periods get wider bars', () {
    test('14 days: per day', () async {
      final d = await _dashboard(_app(), from: '2026-09-01', to: '2026-09-14');
      expect((d.bucketSize, d.buckets.length), (DashboardBucketSize.day, 14));
    });

    test('15 days: per week, Monday to Sunday, cut at the ends', () async {
      final d = await _dashboard(_app(), from: '2026-09-01', to: '2026-09-15');

      expect(d.bucketSize, DashboardBucketSize.week);
      expect((d.buckets.first.from, d.buckets.first.to), (DateTime.utc(2026, 9, 1), DateTime.utc(2026, 9, 6)));
      expect((d.buckets.last.from, d.buckets.last.to), (DateTime.utc(2026, 9, 14), DateTime.utc(2026, 9, 15)));
      expect(d.buckets, hasLength(3));
    });

    test('30 days: five weeks; 91 days: at most 14 bars; 92 days: per month', () async {
      expect((await _dashboard(_app(), from: '2026-09-23', to: '2026-10-22')).buckets, hasLength(5));
      final weeks = await _dashboard(_app(), from: '2026-07-22', to: '2026-10-20');
      expect((weeks.bucketSize, weeks.buckets.length), (DashboardBucketSize.week, 14));
      expect((await _dashboard(_app(), from: '2026-07-22', to: '2026-10-21')).bucketSize, DashboardBucketSize.month);
    });

    test('a year: per month', () async {
      final d = await _dashboard(_app(), from: '2026-01-01', to: '2026-10-22');

      expect(d.bucketSize, DashboardBucketSize.month);
      expect(d.buckets, hasLength(10));
    });
  });

  group('checks', () {
    for (final (from, to) in [('', '2026-10-22'), ('2026-10-22', 'x'), ('2026-10-22', '2026-10-21'), ('2025-01-01', '2026-10-22')]) {
      test('from "$from" to "$to" → 400', () async {
        expect((await _app().get('/dashboard?from=$from&to=$to')).statusCode, 400);
      });
    }

    test('only companies the viewer may see', () async {
      final app = _app();
      app.companies.existingIds = {7, 8};
      app.companies.companies = [company(7, 'Almeco', employees: 3), company(8, 'PCA', employees: 1)];
      app.employees.byCompany = {...app.employees.byCompany, 8: [_employee(21, 'OCO')]};
      app.schedules.userSchedules = [
        ...app.schedules.userSchedules,
        for (final (kind, type) in [(1, 'Work – start'), (2, 'Work – finish')])
          (userId: 21, scheduleId: 2140 + kind, typeName: type, dayId: 4, startHour: 8, startMinute: 0, stopHour: 16, stopMinute: 30, marginMinutes: 5),
      ];
      app.permissions.deniedCompanies = {7};

      final d = await _dashboard(app);

      expect(d.people.map((p) => p.code), ['OCO'], reason: 'nobody of the company the viewer may not see');
      expect((d.employees, d.notStarted), (1, 1));
      expect(app.permissions.checked.map((c) => c.$2).toSet(), contains(Permission.viewReports));
    });

    test('a session is required', () async {
      expect((await TestApp(devUserId: null).get('/dashboard?from=2026-10-01&to=2026-10-02')).statusCode, 401);
    });
  });
}
