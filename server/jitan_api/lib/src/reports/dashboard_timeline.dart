import 'package:jitan_models/jitan_models.dart';

/// Someone's day today as the Dashboard's timeline draws it (Figma V10.3):
/// from their start to their finish, or to now while they work, split where
/// an activity changes what the time goes on (D37, D44). Transport is
/// travel, with the trip's destination when Jitan knows it; anything else
/// is work at its project, or else its place. Pure: no database or clock.
///
/// Time away between a finish and a new start (D34) is not cut out: the
/// bar shows the day from its first start to its last finish.
abstract final class DashboardTimeline {
  /// [start], [finish] and every activity's time are workplace-local
  /// `HH:mm`; [nowMinute] is minutes since local midnight. Empty without a
  /// start.
  static List<DashboardSegment> of({
    required String? start,
    required String? finish,
    required List<ActivityEntry> activities,
    required int nowMinute,
  }) {
    final first = minuteOf(start);
    if (first == null) return const [];
    final ongoing = finish == null;
    final last = minuteOf(finish) ?? nowMinute;
    if (last <= first) {
      return [DashboardSegment(from: start!, to: ongoing ? null : finish, kind: DashboardSegmentKind.work)];
    }

    // From, to, kind, place, and whether the place is a project.
    final parts = <(int, int, DashboardSegmentKind, String?, bool)>[];
    var from = first;
    var kind = DashboardSegmentKind.work;
    String? place;
    var project = false;
    final lines = [...activities]..sort((a, b) => a.timeLocal.compareTo(b.timeLocal));
    for (final line in lines) {
      final at = minuteOf(line.timeLocal);
      if (at == null) continue;
      if (at >= last) break;
      if (at > from) {
        parts.add((from, at, kind, place, project));
        from = at;
      }
      (kind, place, project) = line.kind == ActivityKind.transport
          ? (DashboardSegmentKind.travel, line.placeName, false)
          : (DashboardSegmentKind.work, line.projectName ?? line.placeName, line.projectName != null);
    }
    parts.add((from, last, kind, place, project));

    // One segment for what goes on unchanged.
    final merged = <(int, int, DashboardSegmentKind, String?, bool)>[];
    for (final part in parts) {
      if (merged.lastOrNull case final previous?
          when previous.$3 == part.$3 && previous.$4 == part.$4 && previous.$5 == part.$5) {
        merged[merged.length - 1] = (previous.$1, part.$2, part.$3, part.$4, part.$5);
      } else {
        merged.add(part);
      }
    }
    return [
      for (final (i, (from, to, kind, place, project)) in merged.indexed)
        DashboardSegment(
          from: hhmm(from),
          to: ongoing && i == merged.length - 1 ? null : hhmm(to),
          kind: kind,
          place: place,
          project: project,
        ),
    ];
  }

  /// Where someone working is now: the place of their last segment, unless
  /// they are travelling.
  static String? placeNow(List<DashboardSegment> segments) => switch (segments.lastOrNull) {
    DashboardSegment(to: null, kind: DashboardSegmentKind.work, :final place) => place,
    _ => null,
  };

  /// Minutes since midnight of `HH:mm`, or `null`.
  static int? minuteOf(String? hhmm) {
    final match = RegExp(r'^(\d\d):(\d\d)$').firstMatch(hhmm ?? '');
    return match == null ? null : int.parse(match.group(1)!) * 60 + int.parse(match.group(2)!);
  }

  static String hhmm(int minute) =>
      '${(minute ~/ 60).toString().padLeft(2, '0')}:${(minute % 60).toString().padLeft(2, '0')}';
}
