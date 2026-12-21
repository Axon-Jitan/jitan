import 'package:jitan_models/jitan_models.dart';

import '../time_registration/workplace_clock.dart';
import 'activity_minutes.dart';
import 'activity_repository.dart';

/// How one day's time splits over the kinds of work and the projects (D39,
/// D46): each activity counts until the next one or [last], without the
/// minutes in [left] (the break, or time away). Pure; shared by Today's
/// breakdown and the days of Period.
///
/// Only the day's registered window counts, as for its total (D22, D47):
/// from [first], the rounded start, to [last], the rounded finish or now.
/// The activity the start opened (at [opened], the actual start) counts from
/// [first] even when the rounding moved the start before it; a day started
/// on nothing keeps that time on nothing. Time before [first] or after
/// [last] counts for nothing,
/// so the parts add up to the total (2026-12-21). Every moment is counted on
/// one grid of whole minutes from the window's start, so the seconds of a
/// switch are never lost once per part.
abstract final class ActivitySplit {
  static ({int client, int internal, int other, int transport, int trips, List<ProjectMinutes> projects}) of(
    WorkplaceClock clock,
    List<ActivityRow> rows, {
    DateTime? first,
    DateTime? opened,
    required DateTime last,
    required List<MinuteSpan> left,
    required Map<int, String> projectNames,
    required ActivityKind Function(String typeName) kindOf,
  }) {
    final perProject = <String, int>{};
    final anchor = first ?? (rows.isEmpty ? last : rows.first.at);
    DateTime onGrid(DateTime t) => ActivityMinutes.onGrid(anchor, t);
    var client = 0, internal = 0, other = 0, transport = 0, trips = 0;
    for (final (i, row) in rows.indexed) {
      final next = i + 1 < rows.length ? rows[i + 1].at : last;
      final end = next.isAfter(last) ? last : next;
      final openedByStart = i == 0 && opened != null && !row.at.isAfter(opened);
      final from = onGrid(first == null || (!openedByStart && row.at.isAfter(first)) ? row.at : first);
      final until = onGrid(end);
      final minutes = until.isAfter(from) ? ActivityMinutes.between(clock, from, until, left) : 0;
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
