import '../activities/activity_repository.dart';
import '../database/sql_executor.dart';
import '../projects/project_repository.dart';
import '../time_registration/workplace_clock.dart';

/// The activities of [userIds] from [fromUtc] up to [toUtc], oldest first
/// per employee, with every project's name by its `addressID`.
typedef DayActivityRows = ({Map<int, List<ActivityRow>> rows, Map<int, String> names});
typedef DayActivitiesOf = Future<DayActivityRows> Function(List<int> userIds, DateTime fromUtc, DateTime toUtc);

/// What a day was last spent on, for HR's Project column in Time records
/// (Figma `1807:2`): the project of the day's most recent activity that is
/// not travel (D44). An activity on no project (Stop working on it) leaves
/// the day without one; travel says nothing about it.
class DayProjects {
  const DayProjects(this._executor, this._activities, this._projects);

  final SqlExecutor _executor;
  final ActivityRepository _activities;
  final ProjectRepository _projects;

  /// One read for everyone: the rows, and the project names when any.
  Future<DayActivityRows> of(List<int> userIds, DateTime fromUtc, DateTime toUtc) async {
    if (userIds.isEmpty) return (rows: const <int, List<ActivityRow>>{}, names: const <int, String>{});
    final rows = await _activities.ofUsers(_executor, userIds, fromUtc, toUtc);
    if (rows.isEmpty) return (rows: rows, names: const <int, String>{});
    return (rows: rows, names: {for (final p in await _projects.list(_executor)) p.id: p.fullName});
  }

  /// [rows] per employee and workplace-local date, oldest first.
  static Map<(int, DateTime), List<ActivityRow>> byDay(Map<int, List<ActivityRow>> rows, WorkplaceClock clock) {
    final days = <(int, DateTime), List<ActivityRow>>{};
    for (final MapEntry(key: userId, value: activities) in rows.entries) {
      for (final row in activities) {
        final local = clock.wallClockOf(row.at);
        days.putIfAbsent((userId, DateTime.utc(local.year, local.month, local.day)), () => []).add(row);
      }
    }
    return days;
  }

  /// Each day's most recent project from [rows], oldest first, as
  /// [ActivityRepository.ofUsers] gives them.
  static Map<(int, DateTime), String> latestOf(Map<int, List<ActivityRow>> rows, Map<int, String> names, WorkplaceClock clock) {
    final last = <(int, DateTime), ActivityRow>{};
    for (final MapEntry(key: userId, value: activities) in rows.entries) {
      for (final row in activities) {
        if (row.typeName == ActivityRepository.transportType) continue;
        final local = clock.wallClockOf(row.at);
        last[(userId, DateTime.utc(local.year, local.month, local.day))] = row;
      }
    }
    return {for (final MapEntry(key: day, value: row) in last.entries) day: ?names[row.addressId]};
  }
}
