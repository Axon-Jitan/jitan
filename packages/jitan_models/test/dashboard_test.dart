import 'package:jitan_models/jitan_models.dart';
import 'package:test/test.dart';

void main() {
  final dashboard = Dashboard(
    working: 3,
    finished: 2,
    notStarted: 1,
    people: const [
      DashboardPerson(id: 5, firstName: 'Tom', lastName: 'Dubois', code: 'TDU', status: DashboardPersonStatus.notStarted, plannedStart: '07:30'),
      DashboardPerson(id: 6, firstName: null, lastName: null, code: 'KDV', status: DashboardPersonStatus.finished, start: '07:28', finish: '15:58'),
    ],
    employees: 124,
    employeesSetUp: 109,
    registeredMinutes: 480,
    plannedMinutes: 960,
    bucketSize: DashboardBucketSize.week,
    buckets: [
      DashboardHoursBucket(
        from: DateTime.utc(2026, 10, 19),
        to: DateTime.utc(2026, 10, 25),
        registeredMinutes: 480,
        plannedMinutes: 960,
      ),
    ],
    toReview: 4,
    correctionsWaiting: 2,
  );

  test('comes back the same from JSON', () {
    final back = Dashboard.fromJson(dashboard.toJson());

    expect(back.toJson(), dashboard.toJson());
    expect(back.bucketSize, DashboardBucketSize.week);
    expect(back.buckets.single.from, DateTime.utc(2026, 10, 19));
    expect(back.people.map((p) => (p.code, p.status, p.plannedStart, p.finish)), [
      ('TDU', DashboardPersonStatus.notStarted, '07:30', null),
      ('KDV', DashboardPersonStatus.finished, null, '15:58'),
    ]);
  });

  test('scheduled today is everyone working, finished or not started', () {
    expect(dashboard.scheduled, 6);
  });

  test('an unknown person status is a format error', () {
    final json = dashboard.toJson();
    final people = [
      {...(json['people']! as List).first as Map<String, Object?>, 'status': 'away'},
    ];
    expect(() => Dashboard.fromJson({...json, 'people': people}), throwsFormatException);
  });

  test('employees not set up are the difference', () {
    expect(dashboard.employeesNotSetUp, 15);
  });

  test('an unknown bar size is a format error', () {
    expect(() => Dashboard.fromJson({...dashboard.toJson(), 'bucketSize': 'hour'}), throwsFormatException);
  });

  test('over and under plan, groups, companies and projects round-trip; empty when absent', () {
    const person = DashboardPeriodPerson(id: 4, firstName: 'Nicolas', lastName: 'Lambert', code: 'NLA', registeredMinutes: 1260, plannedMinutes: 2400);
    final back = DashboardPeriodPerson.fromJson(person.toJson());
    expect((back.id, back.code, back.registeredMinutes, back.plannedMinutes, back.differenceMinutes), (4, 'NLA', 1260, 2400, -1140));
    expect(DashboardPeriodPerson.fromJson({...person.toJson(), 'firstName': null}).firstName, isNull);

    final full = Dashboard.fromJson({
      ...dashboard.toJson(),
      'overUnder': [person.toJson()],
      'groups': [const DashboardShare(name: 'Blue collar', registeredMinutes: 600, plannedMinutes: 720).toJson()],
      'companies': [const DashboardShare(name: 'Almeco', registeredMinutes: 900, plannedMinutes: 960).toJson()],
      'projects': [const DashboardProject(id: 3, name: 'Havnegade', workedMinutes: 600, travelMinutes: 45, people: 2).toJson()],
    });
    final again = Dashboard.fromJson(full.toJson());
    expect(again.overUnder.single.code, 'NLA');
    expect((again.groups.single.name, again.groups.single.registeredMinutes, again.groups.single.plannedMinutes), ('Blue collar', 600, 720));
    expect(again.companies.single.name, 'Almeco');
    final project = again.projects.single;
    expect((project.id, project.name, project.workedMinutes, project.travelMinutes, project.people), (3, 'Havnegade', 600, 45, 2));

    final bare = Dashboard.fromJson({...dashboard.toJson()}..removeWhere((k, _) => {'overUnder', 'groups', 'companies', 'projects'}.contains(k)));
    expect([bare.overUnder, bare.groups, bare.companies, bare.projects].every((list) => list.isEmpty), isTrue);
  });

  test('a person\'s day round-trips: where they are and its segments', () {
    const person = DashboardPerson(
      id: 1,
      firstName: 'Hanne',
      lastName: 'Claes',
      code: 'HCL',
      status: DashboardPersonStatus.working,
      start: '07:30',
      place: 'Havnegade',
      segments: [
        DashboardSegment(from: '07:30', to: '09:10', kind: DashboardSegmentKind.work, place: 'Workshop'),
        DashboardSegment(from: '09:10', to: '09:40', kind: DashboardSegmentKind.travel, place: 'Havnegade'),
        DashboardSegment(from: '09:40', kind: DashboardSegmentKind.work, place: 'Havnegade'),
      ],
    );
    final back = DashboardPerson.fromJson(person.toJson());
    expect(back.place, 'Havnegade');
    expect([for (final s in back.segments) (s.from, s.to, s.kind, s.place)], [
      ('07:30', '09:10', DashboardSegmentKind.work, 'Workshop'),
      ('09:10', '09:40', DashboardSegmentKind.travel, 'Havnegade'),
      ('09:40', null, DashboardSegmentKind.work, 'Havnegade'),
    ]);
    final bare = DashboardPerson.fromJson((person.toJson()..remove('segments'))..remove('place'));
    expect(bare.segments, isEmpty);
    expect(bare.place, isNull);
    expect(
      () => DashboardSegment.fromJson({'from': '07:30', 'kind': 'lunch'}),
      throwsFormatException,
    );
  });

  test('the company now, new people and recent changes survive a round trip; an older server sends none', () {
    final json = {
      'working': 0, 'finished': 0, 'notStarted': 0, 'people': <Object?>[], 'employees': 23, 'employeesSetUp': 21,
      'registeredMinutes': 0, 'plannedMinutes': 0, 'bucketSize': 'day', 'buckets': <Object?>[], 'toReview': 0,
      'correctionsWaiting': 0,
    };
    final old = Dashboard.fromJson(json);
    expect((old.inactiveEmployees, old.workplaces, old.newPeople, old.visitors), (0, 0, 0, null));
    expect(old.tablets, isEmpty);
    expect(old.changes, isEmpty);

    final d = Dashboard.fromJson({
      ...json,
      'inactiveEmployees': 2,
      'workplaces': 3,
      'projectLocations': 5,
      'tablets': [
        {'id': 4, 'name': 'Office tablet', 'scansToday': 612, 'lastSeen': '2026-12-17T07:38:00.000Z'},
        {'id': 5, 'name': 'Van tablet', 'scansToday': 0},
      ],
      'visitors': {'inside': 2, 'today': 5, 'inPeriod': 84},
      'newPeople': 2,
      'changes': [
        {'kind': 'employee.created', 'actor': 'Hanne', 'date': '2026-12-17', 'time': '07:58', 'person': 'Ole Berg'},
        {'kind': 'schedule.created', 'actor': 'Hanne', 'date': '2026-12-11', 'time': '10:00', 'name': 'Blue collar'},
      ],
    });
    final again = Dashboard.fromJson(d.toJson());
    expect((again.inactiveEmployees, again.workplaces, again.projectLocations, again.newPeople), (2, 3, 5, 2));
    expect(again.tablets.first.lastSeen, DateTime.utc(2026, 12, 17, 7, 38));
    expect(again.tablets.last.lastSeen, isNull);
    expect((again.visitors!.inside, again.visitors!.today, again.visitors!.inPeriod), (2, 5, 84));
    expect([for (final c in again.changes) (c.kind, c.person, c.name, c.time)], [
      ('employee.created', 'Ole Berg', null, '07:58'),
      ('schedule.created', null, 'Blue collar', '10:00'),
    ]);
  });

  test('a person\'s groups and a stretch at a project survive a round trip', () {
    final p = DashboardPerson.fromJson({
      'id': 1, 'code': 'A', 'status': 'working', 'groups': ['Blue collar'],
      'segments': [{'from': '07:30', 'kind': 'work', 'place': 'Havnegade', 'project': true}],
    });
    final again = DashboardPerson.fromJson(p.toJson());
    expect(again.groups, ['Blue collar']);
    expect(again.segments.single.project, isTrue);
  });
}
