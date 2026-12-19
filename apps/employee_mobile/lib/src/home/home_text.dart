import 'package:flutter/widgets.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../l10n/employee_text_keys.dart';
import '../today/today_text.dart';

/// The words of Home that depend on the day (Figma `1585:2`).
abstract final class HomeText {
  /// "08:00 – 16:30"; a time that is not there is "--:--".
  static String span(String? start, String? finish) => '${start ?? '--:--'} – ${finish ?? '--:--'}';

  /// [span] of a finished day, a time that waits for HR in amber until HR
  /// approves it (Figma `1858:2`, "After sending").
  static InlineSpan daySpan(TimeRecordDay? day) {
    final start = shownTime(day, RegistrationBoundary.start), finish = shownTime(day, RegistrationBoundary.finish);
    TextSpan time(({String? local, DateTime? at, bool pending}) shown) => TextSpan(
      text: shown.local ?? '--:--',
      style: shown.pending ? const TextStyle(color: JitanColors.warning) : null,
    );
    return TextSpan(children: [time(start), const TextSpan(text: ' – '), time(finish)]);
  }

  /// "Since 08:00 · planned finish 16:30"; a start that waits for HR says so.
  static String since(BuildContext context, MyDay day) {
    final start = shownTime(day.day, RegistrationBoundary.start);
    final time = start.local ?? '--:--';
    if (start.pending) {
      return context.t(EmployeeTextKeys.todaySince, args: {'time': time, 'how': context.t(EmployeeTextKeys.todayStartWaitsForHr)});
    }
    return switch (day.scheduledFinish) {
      final finish? => context.t(EmployeeTextKeys.todaySincePlanned, args: {'time': time, 'finish': finish}),
      null => context.t(EmployeeTextKeys.todaySinceOnly, args: {'time': time}),
    };
  }

  /// "Planned 08:00 – 16:30 · 30 min break" under the clock before work.
  static String plannedSpan(BuildContext context, MyDay day) {
    if (day.scheduledStart == null && day.scheduledFinish == null) return context.t(EmployeeTextKeys.todayScheduleNone);
    final breakMinutes = day.breakMinutes ?? 0;
    return [
      context.t(EmployeeTextKeys.todayPlannedTotal, args: {'time': span(day.scheduledStart, day.scheduledFinish)}),
      if (breakMinutes > 0) context.t(EmployeeTextKeys.todayBreak, args: {'minutes': breakMinutes}),
    ].join(' · ');
  }

  /// "+ 42m travel": travel next to the worked time, never in it (D46).
  static String? travelLine(BuildContext context, ActivityBreakdown travel) =>
      travel.transportMinutes > 0 ? _travel(context, travel) : null;

  static String _travel(BuildContext context, ActivityBreakdown travel) {
    final minutes = travel.transportMinutes;
    final time = minutes < 60 ? context.t(EmployeeTextKeys.todayDurationMinutes, args: {'minutes': minutes}) : TodayText.duration(context, minutes);
    return travel.distanceMetres > 0 && travel.tripsWithoutDistance == 0
        ? context.t(EmployeeTextKeys.todayWorkingTravelKm, args: {'time': time, 'km': (travel.distanceMetres / 1000).round()})
        : context.t(EmployeeTextKeys.todayWorkingTravel, args: {'time': time});
  }

  /// "Planned 8h 00m · 30 min break" under a finished day's total. The
  /// planned time is today's schedule as HR set it, shown only.
  static String? plannedLine(BuildContext context, MyDay day) {
    final breakMinutes = day.breakMinutes ?? 0;
    final planned = plannedMinutes(day);
    final parts = [
      if (planned != null) context.t(EmployeeTextKeys.todayPlannedTotal, args: {'time': TodayText.duration(context, planned)}),
      if (breakMinutes > 0) context.t(EmployeeTextKeys.todayBreak, args: {'minutes': breakMinutes}),
    ];
    return parts.isEmpty ? null : parts.join(' · ');
  }

  /// Today's planned work time from the schedule, minus the break; `null`
  /// without a schedule. Shown only: the totals are the server's.
  static int? plannedMinutes(MyDay day) => switch ((_minutes(day.scheduledStart), _minutes(day.scheduledFinish))) {
    (final start?, final finish?) when finish > start => finish - start - (day.breakMinutes ?? 0),
    _ => null,
  };

  static int? _minutes(String? hhmm) {
    if (hhmm == null || hhmm.length < 5) return null;
    return int.parse(hhmm.substring(0, 2)) * 60 + int.parse(hhmm.substring(3, 5));
  }
}
