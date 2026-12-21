import 'package:jitan_api/src/activities/activity_repository.dart';
import 'package:jitan_api/src/activities/activity_split.dart';
import 'package:jitan_api/src/time_registration/workplace_clock.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:test/test.dart';

const _client = 1, _workshop = 2;

ActivityRow _row(String type, int hour, int minute, {int? address}) =>
    (id: hour * 60 + minute, typeName: type, at: DateTime.utc(2026, 12, 21, hour, minute), addressId: address);

ActivityKind _kindOf(String type) => switch (type) {
  'client' => ActivityKind.clientOnSite,
  'internal' => ActivityKind.internal,
  'transport' => ActivityKind.transport,
  _ => ActivityKind.work,
};

/// Kevin's morning (2026-12-21, UTC): started 10:19 on the workshop, switched to
/// the client four seconds later, back, and to the client again.
final _rows = [
  _row('internal', 10, 19, address: _workshop),
  _row('client', 10, 20, address: _client),
  _row('internal', 10, 22, address: _workshop),
  _row('client', 10, 24, address: _client),
];

void main() {
  final clock = WorkplaceClock('Etc/UTC');

  ({int client, int internal, int other, int transport, int trips, List<ProjectMinutes> projects}) split({DateTime? first, required DateTime last}) =>
      ActivitySplit.of(
        clock,
        _rows,
        first: first,
        opened: DateTime.utc(2026, 12, 21, 10, 19),
        last: last,
        left: const [],
        projectNames: {_client: 'P-1057 Cooling towers', _workshop: 'P-0990 Clean the workshop'},
        kindOf: _kindOf,
      );

  test('only the registered window counts: the start rounded up to 10:30 leaves the minutes before it out, as the total does (D22, D47)', () {
    final s = split(first: DateTime.utc(2026, 12, 21, 10, 30), last: DateTime.utc(2026, 12, 21, 10, 44));
    expect((s.client, s.internal), (14, 0), reason: 'the total from 10:30 to 10:44 is 14 minutes');
  });

  test('a start rounded down before the first activity: that activity counts from the rounded start', () {
    final s = split(first: DateTime.utc(2026, 12, 21, 10, 15), last: DateTime.utc(2026, 12, 21, 10, 30));
    expect(s.client + s.internal, 15);
    expect(s.internal, 5 + 2, reason: '10:15–10:20 and 10:22–10:24');
  });

  test('a finish rounded down before the last switch: nothing counts after it', () {
    final s = split(first: DateTime.utc(2026, 12, 21, 10, 15), last: DateTime.utc(2026, 12, 21, 10, 21));
    expect((s.internal, s.client), (5, 1));
  });

  test('a day started on nothing: the first switch counts from when it was made, not from the start', () {
    final rows = [_row('client', 10, 25, address: _client)];
    final s = ActivitySplit.of(
      clock,
      rows,
      first: DateTime.utc(2026, 12, 21, 10, 15),
      opened: DateTime.utc(2026, 12, 21, 10, 19),
      last: DateTime.utc(2026, 12, 21, 10, 45),
      left: const [],
      projectNames: const {},
      kindOf: _kindOf,
    );
    expect(s.client, 20);
  });

  test('a rounded finish before the rounded start: nothing counts, as the total is 0', () {
    final s = split(first: DateTime.utc(2026, 12, 21, 10, 30), last: DateTime.utc(2026, 12, 21, 10, 15));
    expect((s.client, s.internal, s.other), (0, 0, 0));
    expect(s.projects, isEmpty);
  });

  test('switches with seconds: the parts still add up to the whole minutes of the window', () {
    DateTime at(int h, int m, int sec) => DateTime.utc(2026, 12, 21, h, m, sec);
    final rows = <ActivityRow>[
      (id: 1, typeName: 'client', at: at(10, 19, 25), addressId: _client),
      (id: 2, typeName: 'internal', at: at(10, 44, 50), addressId: _workshop),
      (id: 3, typeName: 'client', at: at(10, 45, 40), addressId: _client),
      (id: 4, typeName: 'internal', at: at(10, 55, 30), addressId: _workshop),
    ];
    final first = DateTime.utc(2026, 12, 21, 10, 30), last = at(11, 11, 40);
    final s = ActivitySplit.of(clock, rows, first: first, last: last, left: const [], projectNames: const {}, kindOf: _kindOf);
    expect(s.client + s.internal, last.difference(first).inMinutes, reason: 'Home: 0h 41m, as the total');
  });

  test('the break is left out once, also when a switch falls in it', () {
    final rows = [_row('client', 10, 0, address: _client), _row('internal', 12, 10, address: _workshop)];
    final s = ActivitySplit.of(
      clock,
      rows,
      first: DateTime.utc(2026, 12, 21, 10),
      last: DateTime.utc(2026, 12, 21, 13),
      left: const [(12 * 60, 12 * 60 + 30)],
      projectNames: const {},
      kindOf: _kindOf,
    );
    expect((s.client, s.internal), (120, 30));
  });

  test('without a window: from the first activity, as before', () {
    final s = split(last: DateTime.utc(2026, 12, 21, 10, 30));
    expect((s.internal, s.client), (1 + 2, 2 + 6));
  });
}
