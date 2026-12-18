import 'package:jitan_api/src/reports/dashboard_timeline.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:test/test.dart';

/// A segment as a record, to compare.
(String, String?, DashboardSegmentKind, String?) _seg(DashboardSegment s) => (s.from, s.to, s.kind, s.place);

const _work = DashboardSegmentKind.work, _travel = DashboardSegmentKind.travel;

ActivityEntry _at(String time, ActivityKind kind, {String? project, String? place}) =>
    ActivityEntry(timeLocal: time, kind: kind, projectName: project, placeName: place);

List<(String, String?, DashboardSegmentKind, String?)> _of({
  String? start = '07:30',
  String? finish,
  List<ActivityEntry> activities = const [],
  int now = 12 * 60,
}) => [for (final s in DashboardTimeline.of(start: start, finish: finish, activities: activities, nowMinute: now)) _seg(s)];

void main() {
  test('no start: nothing to draw', () {
    expect(_of(start: null), isEmpty);
  });

  test('no activities: one stretch of work, open while they work', () {
    expect(_of(), [('07:30', null, _work, null)]);
    expect(_of(finish: '15:45'), [('07:30', '15:45', _work, null)]);
  });

  test('activities split the day: work at a project, then a trip to its destination, then work there', () {
    final day = _of(
      activities: [
        _at('07:30', ActivityKind.internal, project: 'Workshop jobs', place: 'Workshop'),
        _at('09:10', ActivityKind.transport, place: 'Havnegade'),
        _at('09:40', ActivityKind.clientOnSite, project: 'Havnegade'),
      ],
    );
    expect(day, [
      ('07:30', '09:10', _work, 'Workshop jobs'),
      ('09:10', '09:40', _travel, 'Havnegade'),
      ('09:40', null, _work, 'Havnegade'),
    ]);
  });

  test('plain work names its place; an activity before the start counts from the start', () {
    expect(_of(activities: [_at('07:00', ActivityKind.work, place: 'Workshop')]), [('07:30', null, _work, 'Workshop')]);
  });

  test('time before the first activity is work with no place', () {
    expect(_of(activities: [_at('08:00', ActivityKind.work, place: 'Workshop')]), [
      ('07:30', '08:00', _work, null),
      ('08:00', null, _work, 'Workshop'),
    ]);
  });

  test('activities after the finish, or still to come, are left out', () {
    final day = _of(
      finish: '15:00',
      activities: [
        _at('07:30', ActivityKind.work, place: 'Workshop'),
        _at('15:00', ActivityKind.transport),
        _at('16:00', ActivityKind.work, place: 'Havnegade'),
      ],
    );
    expect(day, [('07:30', '15:00', _work, 'Workshop')]);
  });

  test('the same activity twice in a row is one stretch', () {
    final day = _of(
      activities: [
        _at('07:30', ActivityKind.transport),
        _at('08:00', ActivityKind.transport),
        _at('08:30', ActivityKind.work, place: 'Workshop'),
      ],
    );
    expect(day, [('07:30', '08:30', _travel, null), ('08:30', null, _work, 'Workshop')]);
  });

  test('a finish not after the start still draws one stretch', () {
    expect(_of(start: '09:00', finish: '09:00'), [('09:00', '09:00', _work, null)]);
    expect(_of(start: '13:00', now: 12 * 60), [('13:00', null, _work, null)]);
  });

  test('where someone is now: their last place while working, nowhere while travelling or finished', () {
    DashboardSegment s(String? to, DashboardSegmentKind kind, String? place) =>
        DashboardSegment(from: '07:30', to: to, kind: kind, place: place);
    expect(DashboardTimeline.placeNow([s(null, _work, 'Havnegade')]), 'Havnegade');
    expect(DashboardTimeline.placeNow([s(null, _travel, 'Havnegade')]), isNull);
    expect(DashboardTimeline.placeNow([s('15:00', _work, 'Havnegade')]), isNull);
    expect(DashboardTimeline.placeNow(const []), isNull);
  });

  test('a stretch at a project says so; one at a workplace or a trip does not', () {
    final day = DashboardTimeline.of(
      start: '07:30',
      finish: null,
      activities: [
        _at('07:30', ActivityKind.work, place: 'Workshop'),
        _at('09:00', ActivityKind.transport, place: 'Havnegade'),
        _at('09:30', ActivityKind.clientOnSite, project: 'Havnegade', place: 'Havnegade'),
      ],
      nowMinute: 12 * 60,
    );
    expect([for (final s in day) (s.place, s.project)], [('Workshop', false), ('Havnegade', false), ('Havnegade', true)]);
    expect(day.last.toJson()['project'], isTrue);
    expect(day.first.toJson().containsKey('project'), isFalse);
  });
}
