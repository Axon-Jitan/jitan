import 'package:jitan_models/jitan_models.dart';

import '../time_records/week_plans.dart';
import '../time_registration/workplace_clock.dart';

/// A stretch of a day in workplace minutes since midnight: from, to.
typedef MinuteSpan = (int, int);

/// How long an activity counts for (D34, D46): pure, shared by Today's
/// breakdown and the project report.
abstract final class ActivityMinutes {
  /// From each finish to the next start of [day]: nothing counts for any
  /// activity then (D34).
  static List<MinuteSpan> timeAway(TimeRecordDay? day) {
    final events = [
      for (final event in day?.events ?? const <TimeRecordEvent>[])
        if (event.active && event.kind == TimeRecordEventKind.registered) event,
    ]..sort((a, b) => a.atLocal.compareTo(b.atLocal));
    final away = <MinuteSpan>[];
    int? finished;
    for (final event in events) {
      final at = minuteOf(event.atLocal);
      if (event.boundary == RegistrationBoundary.finish) {
        finished = at;
      } else if (finished != null) {
        away.add((finished, at));
        finished = null;
      }
    }
    return away;
  }

  /// Whole minutes from [from] to [to], without the minutes in [left].
  static int between(WorkplaceClock clock, DateTime from, DateTime to, List<MinuteSpan> left) {
    final local = clock.wallClockOf(from), localEnd = clock.wallClockOf(to);
    final start = local.hour * 60 + local.minute, end = localEnd.hour * 60 + localEnd.minute;
    var minutes = to.difference(from).inMinutes;
    for (final (out, back) in left) {
      final overlapStart = out > start ? out : start, overlapEnd = back < end ? back : end;
      if (overlapEnd > overlapStart) minutes -= overlapEnd - overlapStart;
    }
    return minutes < 0 ? 0 : minutes;
  }

  /// [t] on the grid of whole minutes from [anchor] (the day's counted
  /// start): parts of a day counted between such moments add up to the
  /// whole minutes of the day, never losing a switch's seconds once per part
  /// (2026-12-21).
  static DateTime onGrid(DateTime anchor, DateTime t) => anchor.add(Duration(minutes: t.difference(anchor).inMinutes));

  /// The schedule's break, as a stretch of the day; none without one.
  static List<MinuteSpan> breakOf(DayPlan? plan) {
    final from = plan?.breakStart, to = plan?.breakFinish;
    if (from == null || to == null) return const [];
    return [(minuteOf(from), minuteOf(to))];
  }

  /// What is left out of a day counted from [from] to [to]: the time away
  /// when there was any (D34), else [breakTime] once the day is longer than
  /// [BreakRule.dayLongerThan] without travel (D13a), else nothing.
  static List<MinuteSpan> leftOut(
    WorkplaceClock clock,
    TimeRecordDay? day,
    List<MinuteSpan> breakTime,
    DateTime? from,
    DateTime to,
  ) {
    if ((day?.awayMinutes ?? 0) > 0) return timeAway(day);
    if (breakTime.isEmpty || from == null) return breakTime;
    final minutes = between(clock, from, to, const []) - (day?.transportMinutes ?? 0);
    return BreakRule.applies(minutes) ? breakTime : const [];
  }

  /// `HH:mm` → minutes since midnight.
  static int minuteOf(String hhmm) => int.parse(hhmm.substring(0, 2)) * 60 + int.parse(hhmm.substring(3, 5));
}
