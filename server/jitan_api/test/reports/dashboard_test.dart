import 'package:jitan_api/src/audit/audit_history_repository.dart';
import 'package:jitan_api/src/auth/permission.dart';
import 'package:jitan_api/src/time_records/time_record_repository.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:test/test.dart';

import '../support/fakes.dart';
import '../support/test_app.dart';

var _id = 0;
RegistrationRow _row(int userId, String type, DateTime at, {bool manual = false, String? comment}) =>
    (id: ++_id, userId: userId, typeName: type, at: at, manualEntry: manual, comment: comment, active: true);

EmployeeSummary _employee(
  int id,
  String code, {
  bool activated = true,
  bool active = true,
  List<String> groups = const [],
  List<int> companyIds = const [],
}) => EmployeeSummary(
  id: id,
  firstName: 'First',
  lastName: code,
  code: code,
  groups: groups,
  isActive: active,
  isActivated: activated,
  companyIds: companyIds,
);

ProjectReportProject _project(int id, String name, {required int worked, int travel = 0, int people = 1}) => ProjectReportProject(
  project: ProjectSummary(id: id, sapNumber: 'P$id', name: name, isClientSite: true, isActive: true),
  workedMinutes: worked,
  travelMinutes: travel,
  trips: 0,
  distanceMetres: 0,
  tripsWithoutDistance: 0,
  employees: [
    for (var i = 0; i < people; i++)
      ProjectReportEmployee(employeeId: i, code: 'E$i', days: 1, workedMinutes: worked, travelMinutes: travel, trips: 0),
  ],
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

  test('today\'s people: everyone, for the lists and counts', () async {
    final app = _app();
    final ids = [for (var i = 0; i < 15; i++) 30 + i];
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
    expect(d.people, hasLength(ids.length));
  });

  test('today against the plan: late beyond the margin, early finish, start passed', () async {
    final app = _app();
    app.timeRecords.rows = [
      ..._start(11, 22, 8, 10), // 10 minutes late: beyond the 5-minute margin
      ..._start(12, 22, 8, 3), // within the margin
      ..._finish(12, 22, 12),
    ];

    final d = await _dashboard(app);
    final byCode = {for (final p in d.people) p.code: p};

    expect((byCode['AAA']!.minutesLate, byCode['AAA']!.minutesEarly, byCode['AAA']!.startPassed), (10, null, false));
    expect((byCode['BBB']!.minutesLate, byCode['BBB']!.minutesEarly), (null, 270));
    expect((byCode['CCC']!.startPassed, byCode['CCC']!.plannedFinish), (true, '16:30'));
    expect(byCode['AAA']!.pastFinish, isFalse);
  });

  test('where today went: one read for who started, segments from their activities, the place they are at now', () async {
    final app = _app();
    app.timeRecords.rows = [
      ..._start(11, 22, 7, 30),
      ..._start(12, 22, 8),
      ..._finish(12, 22, 12),
    ];
    app.dashboardActivities = {
      11: const [
        ActivityEntry(timeLocal: '07:30', kind: ActivityKind.internal, projectName: 'Workshop jobs'),
        ActivityEntry(timeLocal: '10:00', kind: ActivityKind.transport, placeName: 'Havnegade'),
        ActivityEntry(timeLocal: '10:30', kind: ActivityKind.clientOnSite, projectName: 'Havnegade'),
      ],
    };

    final d = await _dashboard(app);
    final byCode = {for (final p in d.people) p.code: p};

    final (ids, from, to) = app.dashboardActivityCalls.single;
    expect(ids..sort(), [11, 12], reason: 'who started today, not who did not');
    expect((from, to), (DateTime.utc(2026, 10, 21, 22), DateTime.utc(2026, 10, 22, 22)), reason: 'the workplace day');
    expect([for (final s in byCode['AAA']!.segments) (s.from, s.to, s.kind, s.place)], [
      ('07:30', '10:00', DashboardSegmentKind.work, 'Workshop jobs'),
      ('10:00', '10:30', DashboardSegmentKind.travel, 'Havnegade'),
      ('10:30', null, DashboardSegmentKind.work, 'Havnegade'),
    ]);
    expect(byCode['AAA']!.place, 'Havnegade');
    expect([for (final s in byCode['BBB']!.segments) (s.from, s.to)], [('08:00', '12:00')]);
    expect(byCode['BBB']!.place, isNull, reason: 'finished');
    expect(byCode['CCC']!.segments, isEmpty);
  });

  test('how today\'s start was registered', () async {
    final app = _app();
    app.timeRecords.rows = [
      _row(11, 'Start – actual – QR', _at(22, 8)),
      _row(12, 'Start – actual – Geofence', _at(22, 8)),
      _row(13, 'Start – actual – Manual', _at(22, 8), manual: true),
    ];

    final d = await _dashboard(app);

    expect({for (final p in d.people) p.code: p.registeredBy}, {
      'AAA': DashboardRegisteredBy.tablet,
      'BBB': DashboardRegisteredBy.automatic,
      'CCC': DashboardRegisteredBy.afterwards,
    });
  });

  test('the part of the day follows today\'s schedules', () async {
    final app = _app()..now = _at(22, 7, 30);
    expect((await _dashboard(app)).dayPart, DashboardDayPart.morning);
    app.now = _at(22, 13);
    expect((await _dashboard(app)).dayPart, DashboardDayPart.midday);
    app.now = _at(22, 17);
    app.timeRecords.rows = [..._start(11, 22, 8)];
    final evening = await _dashboard(app);
    expect(evening.dayPart, DashboardDayPart.evening);
    expect(evening.people.firstWhere((p) => p.code == 'AAA').pastFinish, isTrue);
  });

  test('needs: no group or schedule, a reset without a new password, the schedule source', () async {
    final app = _app();
    app.employees.byCompany = {
      7: [
        EmployeeSummary(id: 11, firstName: 'A', lastName: 'AAA', code: 'AAA', groups: const ['Blue'], isActive: true, isActivated: true),
        EmployeeSummary(id: 12, firstName: 'B', lastName: 'BBB', code: 'BBB', groups: const ['Blue', 'White'], isActive: true, isActivated: true),
        _employee(13, 'CCC', activated: false),
        _employee(14, 'DDD', activated: false),
      ],
    };
    app.onboarding.earlierAccessEvents[13] = 'employee.access.reset';
    app.onboarding.earlierAccessEvents[14] = 'employee.onboarding.completed';

    final needs = (await _dashboard(app)).needs;

    expect(needs.resetPending.items.map((e) => e.code), ['CCC']);
    expect(needs.withoutGroupOrSchedule.items.map((e) => e.code), ['CCC', 'DDD']);
    expect(needs.needsScheduleSource.items.map((e) => e.code), ['BBB']);
    app.scheduleSync.currentSourceGroupId = 3;
    expect((await _dashboard(app)).needs.needsScheduleSource.count, 0);
  });

  test('needs: times added afterwards in the period, newest first; a correction request is not one', () async {
    final app = _app();
    app.timeRecords.rows = [
      _row(11, 'Start – actual – Manual', _at(19, 8), manual: true),
      _row(13, 'Start – actual – Manual', _at(19, 8), manual: true, comment: 'Forgot my phone'),
      _row(12, 'Start – actual – Manual', _at(22, 8, 5), manual: true),
      _row(12, 'Start – actual – Manual', _at(12, 8), manual: true), // before the period
    ];

    final entries = (await _dashboard(app)).needs.addedAfterwards;

    expect(entries.count, 2);
    expect(entries.items.map((e) => (e.employee.code, e.date.day, e.time)), [
      ('BBB', 22, '08:05'),
      ('AAA', 19, '08:00'),
    ]);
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

  test('over and under plan: days that are over, today once finished; most over first, most under last', () async {
    final app = _app();
    app.timeRecords.rows = [
      ..._start(11, 19, 8), ..._finish(11, 19, 18), ..._start(11, 22, 8), // AAA: long Monday, still working today
      ..._start(12, 19, 8), ..._finish(12, 19, 16, 30), ..._start(12, 22, 8), ..._finish(12, 22, 12), // BBB: finished early today
    ];

    final list = (await _dashboard(app)).overUnder;

    expect(list.map((p) => p.code), ['AAA', 'BBB', 'CCC']);
    expect(list[0].plannedMinutes, 480, reason: 'AAA\'s today is not over: it does not count yet');
    expect(list[0].differenceMinutes, greaterThan(0));
    expect(list[1].plannedMinutes, 960, reason: 'BBB finished today: it counts');
    expect(list[1].differenceMinutes, isNegative);
    expect((list[2].registeredMinutes, list[2].plannedMinutes), (0, 480), reason: 'CCC registered nothing on Monday');
  });

  test('over and under plan: nobody right on plan, never a deactivated employee', () async {
    final app = _app();
    app.employees.byCompany = {
      7: [_employee(11, 'AAA'), _employee(12, 'BBB', active: false), _employee(13, 'CCC')],
    };
    app.timeRecords.rows = [..._start(13, 19, 8), ..._finish(13, 19, 16, 30)];

    final list = (await _dashboard(app, from: '2026-10-19', to: '2026-10-21')).overUnder;

    expect(list.map((p) => p.code), ['AAA'], reason: 'CCC worked as planned; BBB is deactivated');
  });

  test('by group and by company: members\' hours of planned, someone in several counted in each', () async {
    final app = _app();
    app.companies.existingIds = {7, 8};
    app.companies.companies = [company(7, 'Almeco', employees: 3), company(8, 'Bouwco', employees: 1)];
    app.employees.byCompany = {
      7: [
        _employee(11, 'AAA', groups: ['Blue collar'], companyIds: [7, 8]),
        _employee(12, 'BBB', groups: ['Blue collar', 'White collar'], companyIds: [7]),
        _employee(13, 'CCC', companyIds: [7]),
      ],
    };
    app.timeRecords.rows = [..._start(11, 19, 8), ..._finish(11, 19, 16, 30), ..._start(12, 19, 8), ..._finish(12, 19, 16, 30)];

    final d = await _dashboard(app, from: '2026-10-19', to: '2026-10-21');

    expect([for (final g in d.groups) (g.name, g.registeredMinutes, g.plannedMinutes)], [
      ('Blue collar', 960, 960),
      ('White collar', 480, 480),
    ]);
    expect([for (final c in d.companies) (c.name, c.registeredMinutes, c.plannedMinutes)], [
      ('Almeco', 960, 1440),
      ('Bouwco', 480, 480),
    ]);
  });

  test('hours by project: the period up to today, most hours first, projects with nothing left out', () async {
    final app = _app()
      ..dashboardProjects = [
        _project(1, 'Havnegade', worked: 600, travel: 60, people: 2),
        _project(2, 'Empty', worked: 0),
        _project(3, 'Nordhavn school', worked: 900, people: 3),
        _project(4, 'Only travel', worked: 0, travel: 45),
      ];

    final d = await _dashboard(app, from: '2026-10-19', to: '2026-10-25');

    expect([for (final p in d.projects) (p.name, p.workedMinutes, p.travelMinutes, p.people)], [
      ('Nordhavn school', 900, 0, 3),
      ('Havnegade', 600, 60, 2),
      ('Only travel', 0, 45, 1),
    ]);
    final (employees, first, last) = app.dashboardProjectCalls.single;
    expect(employees.map((e) => e.code), ['AAA', 'BBB', 'CCC']);
    expect((first, last), (DateTime.utc(2026, 10, 19), DateTime.utc(2026, 10, 22)), reason: 'nothing is worked after today');

    await _dashboard(app, from: '2026-10-26', to: '2026-10-30');
    expect(app.dashboardProjectCalls, hasLength(1), reason: 'a period still to come has no hours');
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

  group('the Worked vs planned line', () {
    test('three months: a point per day', () async {
      final d = await _dashboard(_app(), from: '2026-07-22', to: '2026-10-21');
      expect((d.bucketSize, d.buckets.length), (DashboardBucketSize.day, 92));
    });

    test('longer: per week, Monday to Sunday, cut at the ends', () async {
      final d = await _dashboard(_app(), from: '2026-07-22', to: '2026-10-22');

      expect(d.bucketSize, DashboardBucketSize.week);
      expect((d.buckets.first.from, d.buckets.first.to), (DateTime.utc(2026, 7, 22), DateTime.utc(2026, 7, 26)));
      expect(d.buckets.last.from, DateTime.utc(2026, 10, 19));
      expect(d.buckets.last.to, DateTime.utc(2026, 10, 22));
    });

    test('a year: per week', () async {
      final d = await _dashboard(_app(), from: '2026-01-01', to: '2026-10-22');

      expect(d.bucketSize, DashboardBucketSize.week);
      expect(d.buckets, hasLength(43));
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

  test('around the company: inactive employees, places and tablets, visitors, as the readers give them', () async {
    final app = _app();
    app.employees.byCompany = {
      7: [_employee(11, 'AAA'), _employee(12, 'BBB'), _employee(14, 'DDD', active: false)],
    };
    app.dashboardPlaces = (
      workplaces: 3,
      projectLocations: 5,
      tablets: [DashboardTablet(id: 4, name: 'Office tablet', scansToday: 612, lastSeen: DateTime.utc(2026, 10, 22, 11, 38))],
    );
    app.dashboardVisitors = const DashboardVisitors(inside: 2, today: 5, inPeriod: 84);

    final d = await _dashboard(app);

    expect((d.employees, d.inactiveEmployees, d.workplaces, d.projectLocations), (2, 1, 3, 5));
    expect((d.tablets.single.name, d.tablets.single.scansToday, d.tablets.single.lastSeen), ('Office tablet', 612, DateTime.utc(2026, 10, 22, 11, 38)));
    expect((d.visitors!.inside, d.visitors!.today, d.visitors!.inPeriod), (2, 5, 84));
    // Today and the period as UTC moments of workplace midnights (Brussels, summer time).
    expect(app.dashboardPlacesCalls.single, (DateTime.utc(2026, 10, 21, 22), DateTime.utc(2026, 10, 22, 22)));
    expect(app.dashboardVisitorCalls.single.$3, DateTime.utc(2026, 10, 18, 22));
    expect(app.dashboardVisitorCalls.single.$4, DateTime.utc(2026, 10, 22, 22));
  });

  test('no visitors where the server has none', () async {
    final d = await _dashboard(_app());
    expect(d.visitors, isNull);
  });

  test('new people: employees added in the period, only those of the viewer\'s companies', () async {
    final app = _app()..dashboardCreated = {11, 12, 99};
    final d = await _dashboard(app);
    expect(d.newPeople, 2);
    expect(app.dashboardCreatedCalls.single, (DateTime.utc(2026, 10, 18, 22), DateTime.utc(2026, 10, 22, 22)));
  });

  test('recent changes: about the viewer\'s employees and companies, and shared things; not about others', () async {
    final app = _app();
    AuditHistoryRow row(String kind, int hour, {int? target, int? company, String? group}) => (
      id: hour,
      at: DateTime.utc(2026, 10, 22, hour),
      kind: kind,
      actorId: 1,
      actorFirstName: 'Hanne',
      actorCode: 'HR1',
      targetId: target,
      targetFirstName: target == null ? null : 'First',
      targetLastName: target == null ? null : 'E$target',
      targetCode: target == null ? null : 'E$target',
      companyId: company,
      groupName: group,
      companyName: company == null ? null : 'Company $company',
      addressName: null,
      deviceName: null,
    );
    app.dashboardChanges = [
      row('employee.created', 11, target: 11, company: 7),
      row('employee.created', 10, target: 99, company: 8),
      row('company.renamed', 9, company: 8),
      row('company.renamed', 8, company: 7),
      row('group.created', 7, group: 'Night'),
    ];

    final d = await _dashboard(app);

    expect([for (final c in d.changes) (c.kind, c.person ?? c.name)], [
      ('employee.created', 'First E11'),
      ('company.renamed', 'Company 7'),
      ('group.created', 'Night'),
    ]);
    expect(d.changes.first.time, '13:00');
    expect(app.dashboardChangesSince.single, app.now.toUtc().subtract(const Duration(days: 62)));
  });

  test('today\'s people carry their groups, each once, by name', () async {
    final app = _app();
    app.employees.byCompany = {
      7: [_employee(11, 'AAA', groups: const ['White', 'Blue', 'White'])],
    };
    final d = await _dashboard(app);
    expect(d.people.single.groups, ['Blue', 'White']);
  });
}
