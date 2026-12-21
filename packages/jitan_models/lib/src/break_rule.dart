import 'time_record.dart';

/// When the planned break comes off a day (D13a, product owner 2026-12-21).
/// The server applies it; the apps' running total mirrors it for display.
///
/// Only a day of more than 4 hours, counted from the rounded start without
/// travel, loses its break. A shorter day keeps every minute, even when it
/// runs over the break's time. Time away replaces the break and always
/// comes off (D34).
abstract final class BreakRule {
  /// A day must be longer than this for its break to come off.
  static const dayLongerThan = Duration(hours: 4);

  /// Whether a day of [minutes] (before any break) loses its break.
  static bool applies(int minutes) => minutes > dayLongerThan.inMinutes;

  /// Whether the finished [day] lost its planned break: rounded start and
  /// finish known, no time away (it replaces the break), and the day without
  /// travel longer than [dayLongerThan].
  static bool takenOff(TimeRecordDay? day) {
    final start = day?.start?.rounded, finish = day?.finish?.rounded;
    if (day == null || start == null || finish == null || day.awayMinutes > 0) return false;
    return applies(finish.difference(start).inMinutes - day.transportMinutes);
  }
}
