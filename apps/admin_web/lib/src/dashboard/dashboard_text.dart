import 'package:flutter/widgets.dart';
import 'package:jitan_core/jitan_core.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../l10n/admin_text_keys.dart';

/// The words and numbers of the Dashboard.
abstract final class DashboardText {
  /// "3,127".
  static String number(int value) => value.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+$)'), (_) => ',');

  /// A time of day: "08:40".
  static String clock(DateTime time) =>
      '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';

  /// Whole hours: "3,127h".
  static String hours(BuildContext context, int minutes) =>
      context.t(AdminTextKeys.reportHours, args: {'hours': number((minutes / 60).round())});

  /// "40 min", "2 h", "1 h 40 min".
  static String duration(BuildContext context, int minutes) {
    final hours = minutes ~/ 60, rest = minutes % 60;
    if (hours == 0) return context.t(AdminTextKeys.dashboardMinutes, args: {'minutes': '$rest'});
    if (rest == 0) return context.t(AdminTextKeys.dashboardWholeHours, args: {'hours': '$hours'});
    return context.t(AdminTextKeys.dashboardHoursMinutes, args: {'hours': '$hours', 'minutes': '$rest'});
  }

  /// Minutes since midnight of a workplace-local "HH:mm", or `null`.
  static int? minuteOf(String? hhmm) {
    final match = RegExp(r'^(\d\d):(\d\d)$').firstMatch(hhmm ?? '');
    return match == null ? null : int.parse(match.group(1)!) * 60 + int.parse(match.group(2)!);
  }

  /// "Sat 19 Dec".
  static String shortDate(BuildContext context, DateTime date) =>
      '${context.t(CommonTextKeys.weekdayShort[date.weekday - 1])} ${date.day} '
      '${context.t(CommonTextKeys.monthShort[date.month - 1])}';

  /// "Saturday 31 October".
  static String longDate(BuildContext context, DateTime date) =>
      '${context.t(CommonTextKeys.weekdayLong[date.weekday - 1])} ${date.day} '
      '${context.t(CommonTextKeys.monthLong[date.month - 1])}';
}
