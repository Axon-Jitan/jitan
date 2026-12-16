import 'package:flutter/widgets.dart';
import 'package:jitan_core/jitan_core.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../l10n/admin_text_keys.dart';

/// The words and numbers of the Reports page.
abstract final class ReportText {
  /// "158h 30m", "160h".
  static String hours(BuildContext context, int minutes) {
    final m = minutes.abs() % 60;
    return context.t(
      m == 0 ? AdminTextKeys.reportHours : AdminTextKeys.reportHoursMinutes,
      args: {'hours': minutes.abs() ~/ 60, 'minutes': m.toString().padLeft(2, '0')},
    );
  }

  /// "+6h", "−1h 30m", "0h".
  static String difference(BuildContext context, int minutes) =>
      '${minutes > 0 ? '+' : minutes < 0 ? '−' : ''}${hours(context, minutes)}';

  /// "1 268 km" for [metres]; "Unknown" when none of the [trips] has a
  /// distance ([unknown] of them have none); nothing without trips. A cell
  /// with nothing to say stays empty (Figma `HR / Reports V5` `1723:2`).
  static String distance(BuildContext context, int trips, int metres, int unknown) {
    if (trips == 0) return '';
    if (distanceUnknown(trips, metres, unknown)) return context.t(AdminTextKeys.reportDistanceUnknown);
    final km = (metres / 1000).round().toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+$)'), (_) => ' ');
    return context.t(AdminTextKeys.reportKilometres, args: {'km': km});
  }

  /// Trips were made and Jitan has a distance for none of them.
  static bool distanceUnknown(int trips, int metres, int unknown) => trips > 0 && metres == 0 && unknown > 0;

  /// "52h 15m"; nothing without any.
  static String hoursOrNone(BuildContext context, int minutes) => minutes == 0 ? '' : hours(context, minutes);

  /// "Hanne Claes", or the code without a name.
  static String person(String? firstName, String? lastName, String code) {
    final name = [firstName, lastName].whereType<String>().where((n) => n.isNotEmpty).join(' ');
    return name.isEmpty ? code : name;
  }

  /// "Thu 22 October".
  static String day(BuildContext context, DateTime date) =>
      '${context.t(CommonTextKeys.weekdayShort[date.weekday - 1])} ${date.day} '
      '${context.t(CommonTextKeys.monthLong[date.month - 1])}';

  /// "Wed 11 Nov" (an employee's days on a phone).
  static String shortDay(BuildContext context, DateTime date) =>
      '${context.t(CommonTextKeys.weekdayShort[date.weekday - 1])} ${date.day} '
      '${context.t(CommonTextKeys.monthShort[date.month - 1])}';

  static String name(HoursReportEmployee e) => person(e.firstName, e.lastName, e.code);
}
