import 'package:jitan_models/jitan_models.dart';

/// Where someone's day stands, for the timeline's Status filter.
enum DashboardDayStatus { notIn, notStarted, working, travelling, finished }

/// The timeline's filters (Figma V11 `1799:2`): a group, a project, a place
/// and a status, each "All" when `null`. Pure: every choice comes from what
/// the server sent about today's people.
class DashboardTimelineFilter {
  const DashboardTimelineFilter({this.group, this.project, this.place, this.status});

  final String? group;
  final String? project;
  final String? place;
  final DashboardDayStatus? status;

  bool get isEmpty => group == null && project == null && place == null && status == null;

  DashboardTimelineFilter withGroup(String? value) =>
      DashboardTimelineFilter(group: value, project: project, place: place, status: status);
  DashboardTimelineFilter withProject(String? value) =>
      DashboardTimelineFilter(group: group, project: value, place: place, status: status);
  DashboardTimelineFilter withPlace(String? value) =>
      DashboardTimelineFilter(group: group, project: project, place: value, status: status);
  DashboardTimelineFilter withStatus(DashboardDayStatus? value) =>
      DashboardTimelineFilter(group: group, project: project, place: place, status: value);

  static DashboardDayStatus statusOf(DashboardPerson p) => switch (p.status) {
    DashboardPersonStatus.notStarted => p.startPassed ? DashboardDayStatus.notIn : DashboardDayStatus.notStarted,
    DashboardPersonStatus.working => p.travellingSince != null ? DashboardDayStatus.travelling : DashboardDayStatus.working,
    DashboardPersonStatus.finished => DashboardDayStatus.finished,
  };

  /// Projects someone worked at today.
  static Set<String> projectsOf(DashboardPerson p) => {
    for (final s in p.segments)
      if (s.kind == DashboardSegmentKind.work && s.project) ?s.place,
  };

  /// Workplaces someone worked at today: not a project, not a trip.
  static Set<String> placesOf(DashboardPerson p) => {
    for (final s in p.segments)
      if (s.kind == DashboardSegmentKind.work && !s.project) ?s.place,
  };

  bool matches(DashboardPerson p) =>
      (group == null || p.groups.contains(group)) &&
      (project == null || projectsOf(p).contains(project)) &&
      (place == null || placesOf(p).contains(place)) &&
      (status == null || statusOf(p) == status);

  /// Every choice each filter has today, by name; statuses in their order.
  static ({List<String> groups, List<String> projects, List<String> places, List<DashboardDayStatus> statuses}) choicesOf(
    List<DashboardPerson> people,
  ) {
    List<String> sorted(Iterable<String> names) => names.toSet().toList()..sort();
    final statuses = {for (final p in people) statusOf(p)};
    return (
      groups: sorted([for (final p in people) ...p.groups]),
      projects: sorted([for (final p in people) ...projectsOf(p)]),
      places: sorted([for (final p in people) ...placesOf(p)]),
      statuses: [for (final s in DashboardDayStatus.values) if (statuses.contains(s)) s],
    );
  }
}
