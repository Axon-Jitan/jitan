import 'package:jitan_models/jitan_models.dart';

import '../database/sql_executor.dart';
import '../locations/location_repository.dart';
import '../projects/project_repository.dart';
import '../time_registration/workplace_clock.dart';
import 'activity_minutes.dart';
import 'activity_repository.dart';
import 'activity_split.dart';
import 'trip_kilometres.dart';

/// One day of Period: its lines, and how its time splits up to a moment,
/// without the minutes left out (the break, or time away). The split has no
/// driving distances: Period shows a trip's distance on its own line.
typedef DayActivities = ({List<ActivityEntry> lines, ActivityBreakdown Function(DateTime? from, DateTime? opened, DateTime until, List<MinuteSpan> left) split});

/// The lines of a day's activities as the phone shows them (Home's timeline
/// and Period's, 2026-11-13): each activity with its project or place, and
/// transports in a row as one line with their distance. Read-only, from the
/// `tblTimeReg` "Activity – …" rows (D44).
class ActivityEntries {
  ActivityEntries({
    required this._activities,
    required this._projects,
    required this._locations,
    required this._kilometres,
    required this._executor,
    required this._clock,
  });

  final ActivityRepository _activities;
  final ProjectRepository _projects;
  final LocationRepository _locations;
  final TripKilometres _kilometres;
  final SqlExecutor _executor;
  final WorkplaceClock _clock;

  static const _typeNames = {
    'Activity – Work': ActivityKind.work,
    'Activity – Client on site': ActivityKind.clientOnSite,
    'Activity – Client in-house': ActivityKind.clientInHouse,
    'Activity – Internal': ActivityKind.internal,
    ActivityRepository.transportType: ActivityKind.transport,
  };

  /// The kind of activity a `tblTimeReg` type name stands for; plain work
  /// when it is none of them.
  static ActivityKind kindOf(String typeName) => _typeNames[typeName] ?? ActivityKind.work;

  /// [userId]'s lines from [from] up to [to] (UTC), oldest first.
  Future<List<ActivityEntry>> between(int userId, DateTime from, DateTime to) async {
    final rows = await _activities.between(_executor, userId, from, to);
    if (rows.isEmpty) return const [];
    final places = await _kilometres.placesOf([userId], from, to);
    return _linesOf(rows, await _names(), places[(userId, _kilometres.dateOf(rows.first.at))] ?? TripKilometres.noPlaces);
  }

  /// [userId]'s lines per workplace-local day, from [first] to [last]
  /// (both dates inclusive), each with the way to split the day's time once
  /// its end is known. Days without activities are left out.
  Future<Map<DateTime, DayActivities>> byDay(int userId, DateTime first, DateTime last) async {
    final from = _clock.utcOf(DateTime(first.year, first.month, first.day));
    final to = _clock.utcOf(DateTime(last.year, last.month, last.day + 1));
    final rows = await _activities.between(_executor, userId, from, to);
    if (rows.isEmpty) return const {};
    final byDate = <DateTime, List<ActivityRow>>{};
    for (final row in rows) {
      final local = _clock.wallClockOf(row.at);
      byDate.putIfAbsent(DateTime.utc(local.year, local.month, local.day), () => []).add(row);
    }
    final names = await _names();
    final places = await _kilometres.placesOf([userId], from, to);
    return {
      for (final MapEntry(:key, :value) in byDate.entries)
        key: (
          lines: await _linesOf(value, names, places[(userId, key)] ?? TripKilometres.noPlaces),
          split: (DateTime? from, DateTime? opened, DateTime until, List<MinuteSpan> left) {
            final split = ActivitySplit.of(
              _clock,
              value,
              first: from,
              opened: opened,
              last: until,
              left: left,
              projectNames: names.projects,
              kindOf: (typeName) => _typeNames[typeName] ?? ActivityKind.work,
            );
            return ActivityBreakdown(
              clientMinutes: split.client,
              internalMinutes: split.internal,
              otherMinutes: split.other,
              transportMinutes: split.transport,
              trips: split.trips,
              projects: split.projects,
            );
          },
        ),
    };
  }

  /// The lines of [userIds] from [from] up to [to] (UTC), within one
  /// workplace day, oldest first; who has none is left out. One read for
  /// everyone, and no driving distances: a trip names where it went, never
  /// how far (the HR Dashboard's timeline, Figma V10.3).
  Future<Map<int, List<ActivityEntry>>> ofUsers(List<int> userIds, DateTime from, DateTime to) async {
    final rows = await _activities.ofUsers(_executor, userIds, from, to);
    if (rows.isEmpty) return const {};
    final names = await _names();
    final places = await _kilometres.placesOf(rows.keys.toList(), from, to);
    return {
      for (final MapEntry(key: userId, value: day) in rows.entries)
        userId: await _linesOf(
          day,
          names,
          places[(userId, _kilometres.dateOf(day.first.at))] ?? TripKilometres.noPlaces,
          distances: false,
        ),
    };
  }

  /// Project names (every project, so an old day still names one that was
  /// switched off since) and place names, by `addressID`.
  Future<({Map<int, String> projects, Map<int, String> places})> _names() async => (
    projects: {for (final p in await _projects.list(_executor)) p.id: p.fullName},
    places: {for (final l in await _locations.all(_executor)) l.id: l.name},
  );

  /// One day's rows as lines: transports in a row are one line, with how
  /// long the trip took (to the next activity, in the minutes the timeline
  /// shows; none while still on the way). Of two activities in the same
  /// minute only the later one is a line: the first was replaced at once
  /// (the project a start stored, then the one chosen). Without
  /// [distances], a trip's line has no metres.
  Future<List<ActivityEntry>> _linesOf(
    List<ActivityRow> rows,
    ({Map<int, String> projects, Map<int, String> places}) names,
    DayPlaces dayPlaces, {
    bool distances = true,
  }) async {
    final trips = distances
        ? await _kilometres.distancesOf(rows, dayPlaces)
        : [for (final trip in TripKilometres.tripsOf(rows, dayPlaces)) (trip: trip, metres: null)];
    bool isTransport(int i) => rows[i].typeName == ActivityRepository.transportType;
    var trip = 0;
    final lines = <ActivityEntry>[];
    for (final (i, row) in rows.indexed) {
      if (!isTransport(i)) {
        final line = ActivityEntry(
          timeLocal: _time(row.at),
          kind: _typeNames[row.typeName] ?? ActivityKind.work,
          projectName: names.projects[row.addressId],
          placeName: names.places[row.addressId],
        );
        final previous = lines.lastOrNull;
        if (previous != null && previous.kind != ActivityKind.transport && previous.timeLocal == line.timeLocal) {
          lines.removeLast();
        }
        lines.add(line);
      } else if (i == 0 || !isTransport(i - 1)) {
        final (trip: to, :metres) = trips[trip++];
        final arrived = rows.skip(i + 1).where((r) => r.typeName != ActivityRepository.transportType).firstOrNull;
        lines.add(
          ActivityEntry(
            timeLocal: _time(row.at),
            kind: ActivityKind.transport,
            placeName: names.places[to.to],
            metres: metres,
            minutes: arrived == null ? null : _minuteOf(arrived.at) - _minuteOf(row.at),
          ),
        );
      }
    }
    return lines;
  }

  /// Minutes since midnight on the workplace's clock, as the timeline shows it.
  int _minuteOf(DateTime at) {
    final local = _clock.wallClockOf(at);
    return local.hour * 60 + local.minute;
  }

  String _time(DateTime at) {
    final local = _clock.wallClockOf(at);
    return '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
  }
}
