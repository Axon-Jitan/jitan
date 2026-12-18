import '../activities/activity_repository.dart';
import '../database/sql_executor.dart';
import '../projects/project_repository.dart';
import '../time_registration/workplace_clock.dart';

/// Each day's most recent project, by employee and workplace-local date
/// (UTC-flagged midnight), for [userIds] from [fromUtc] up to [toUtc].
typedef DayProjectsOf = Future<Map<(int, DateTime), String>> Function(List<int> userIds, DateTime fromUtc, DateTime toUtc);

/// What a day was last spent on, for HR's Project column in Time records
/// (Figma `1807:2`): the project of the day's most recent activity that is
/// not travel (D44). An activity on no project (Stop working on it) leaves
/// the day without one; travel says nothing about it.
class DayProjects {
  const DayProjects(this._executor, this._activities, this._projects, this._clock);

  final SqlExecutor _executor;
  final ActivityRepository _activities;
  final ProjectRepository _projects;
  final WorkplaceClock _clock;

  Future<Map<(int, DateTime), String>> latest(List<int> userIds, DateTime fromUtc, DateTime toUtc) async {
    if (userIds.isEmpty) return const {};
    final rows = await _activities.ofUsers(_executor, userIds, fromUtc, toUtc);
    if (rows.isEmpty) return const {};
    final names = {for (final p in await _projects.list(_executor)) p.id: p.fullName};
    return latestOf(rows, names, _clock);
  }

  /// [latest] without the database: [rows] oldest first, as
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
