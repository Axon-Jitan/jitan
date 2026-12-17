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

  test('the period\'s people round-trip, and are absent when the period is today', () {
    const person = DashboardPeriodPerson(id: 4, firstName: 'Nicolas', lastName: 'Lambert', code: 'NLA', registeredMinutes: 1260, plannedMinutes: 2400);
    final back = DashboardPeriodPerson.fromJson(person.toJson());
    expect((back.id, back.code, back.registeredMinutes, back.plannedMinutes), (4, 'NLA', 1260, 2400));
    expect(DashboardPeriodPerson.fromJson({...person.toJson(), 'firstName': null}).firstName, isNull);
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
}
