import 'package:jitan_models/jitan_models.dart';

import '../time_registration/workplace_clock.dart';
import 'activity_minutes.dart';
import 'activity_repository.dart';

/// How one day's time splits over the kinds of work and the projects (D39,
/// D46): each activity counts until the next one or [last], without the
/// minutes in [left] (the break, or time away). Pure; shared by Today's
/// breakdown and the days of Period.
abstract final class ActivitySplit {
  static ({int client, int internal, int other, int transport, int trips, List<ProjectMinutes> projects}) of(
    WorkplaceClock clock,
    List<ActivityRow> rows, {
    required DateTime last,
    required List<MinuteSpan> left,
    required Map<int, String> projectNames,
    required ActivityKind Function(String typeName) kindOf,
  }) {
    final perProject = <String, int>{};
    var client = 0, internal = 0, other = 0, transport = 0, trips = 0;
    for (final (i, row) in rows.indexed) {
      final end = i + 1 < rows.length ? rows[i + 1].at : last;
      final minutes = end.isAfter(row.at) ? ActivityMinutes.between(clock, row.at, end, left) : 0;
      final kind = kindOf(row.typeName);
      final project = projectNames[row.addressId];
      if (project != null && kind != ActivityKind.transport) {
        perProject[project] = (perProject[project] ?? 0) + minutes;
      }
      switch (kind) {
        case ActivityKind.clientOnSite || ActivityKind.clientInHouse:
          client += minutes;
        case ActivityKind.internal:
          internal += minutes;
        case ActivityKind.work:
          other += minutes;
        case ActivityKind.transport:
          transport += minutes;
          if (i == 0 || kindOf(rows[i - 1].typeName) != ActivityKind.transport) trips++;
      }
    }
    return (
      client: client,
      internal: internal,
      other: other,
      transport: transport,
      trips: trips,
      projects: [
        for (final MapEntry(:key, :value) in perProject.entries.toList()..sort((a, b) => b.value.compareTo(a.value)))
          if (value > 0) ProjectMinutes(name: key, minutes: value),
      ],
    );
  }
}
