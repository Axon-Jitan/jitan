import 'package:jitan_models/jitan_models.dart';

import '../database/sql_executor.dart';
import '../locations/location_repository.dart';
import '../projects/project_repository.dart';
import '../terminals/terminal_presence.dart';
import '../terminals/terminal_repository.dart';
import '../visitors/visit_repository.dart';

/// Places and tablets as they are now: shared by every company (D44,
/// GAP-09), so the same for everyone who opens the Dashboard.
typedef DashboardPlaces = ({int workplaces, int projectLocations, List<DashboardTablet> tablets});

/// What Around the company counts beyond the employees (Figma V11): active
/// workplaces and project locations, each active tablet with its scans
/// today and when it last checked in, and visitors where the server has
/// them (GAP-10). Read when the Dashboard opens; nothing is stored.
class DashboardCompanyOverview {
  DashboardCompanyOverview({
    required this._executor,
    required this._presence,
    this._locations = const LocationRepository(),
    this._projects = const ProjectRepository(),
    this._terminals = const TerminalRepository(),
    this._visits,
  });

  final SqlExecutor _executor;
  final TerminalPresence _presence;
  final LocationRepository _locations;
  final ProjectRepository _projects;
  final TerminalRepository _terminals;

  /// `null` without visitors.
  final VisitRepository? _visits;

  /// Today runs from [todayFromUtc] to [todayToUtc] (not included).
  Future<DashboardPlaces> places(DateTime todayFromUtc, DateTime todayToUtc) async {
    final workplaces = (await _locations.all(_executor, withProjects: false)).where((l) => l.isActive).length;
    final projects = (await _projects.list(_executor, activeOnly: true)).length;
    final tablets = [
      for (final t in await _terminals.list(_executor))
        if (t.isActive) t,
    ];
    final scans = await _terminals.scansBetween(_executor, [for (final t in tablets) t.id], todayFromUtc, todayToUtc);
    return (
      workplaces: workplaces,
      projectLocations: projects,
      tablets: [
        for (final t in tablets)
          DashboardTablet(id: t.id, name: t.name, scansToday: scans[t.id] ?? 0, lastSeen: _presence.lastSeen(t.id)),
      ],
    );
  }

  /// `null` where the server has no visitors. Today and the period each run
  /// to their `…ToUtc`, not included.
  Future<DashboardVisitors?> visitors({
    required DateTime todayFromUtc,
    required DateTime todayToUtc,
    required DateTime periodFromUtc,
    required DateTime periodToUtc,
  }) async {
    final visits = _visits;
    if (visits == null) return null;
    return DashboardVisitors(
      inside: await visits.countOpen(_executor),
      today: await visits.countBetween(_executor, todayFromUtc, todayToUtc),
      inPeriod: await visits.countBetween(_executor, periodFromUtc, periodToUtc),
    );
  }
}
