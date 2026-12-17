import 'json_reading.dart';

/// A birthday as HR enters it: day and month, never the year (product
/// owner, 2026-12-17). Stored in the proposed `tblUser.userBirthDay` and
/// `tblUser.userBirthMonth` (PROPOSED_TABLES.md). Personal data: never logged.
class Birthday {
  const Birthday._(this.day, this.month);

  /// `null` when [day] is not a day of [month] in a leap year (so 29 February
  /// is a birthday, 30 February is not).
  static Birthday? of(int day, int month) => isValid(day, month) ? Birthday._(day, month) : null;

  factory Birthday.fromJson(Map<String, Object?> json) {
    final day = json.readInt(fieldDay);
    final month = json.readInt(fieldMonth);
    return of(day, month) ?? (throw const FormatException('Expected a birthday with a real day and month.'));
  }

  /// Wire names.
  static const fieldDay = 'day';
  static const fieldMonth = 'month';

  /// 1..31.
  final int day;

  /// 1..12.
  final int month;

  /// Whether [day] [month] is a date in some year.
  static bool isValid(int day, int month) =>
      month >= 1 && month <= 12 && day >= 1 && day <= DateTime.utc(2024, month + 1, 0).day;

  /// The day it falls on in [year]: 29 February is celebrated on 28 February
  /// when [year] has none (product owner, 2026-12-17).
  DateTime inYear(int year) {
    final last = DateTime.utc(year, month + 1, 0).day;
    return DateTime.utc(year, month, day > last ? last : day);
  }

  /// Whether the calendar day [date] (only its year, month and day count)
  /// is this birthday.
  bool isOn(DateTime date) {
    final day = inYear(date.year);
    return day.month == date.month && day.day == date.day;
  }

  /// The first day on or after the calendar day [from] that is this
  /// birthday, as a UTC date.
  DateTime next(DateTime from) {
    final start = DateTime.utc(from.year, from.month, from.day);
    final thisYear = inYear(start.year);
    return thisYear.isBefore(start) ? inYear(start.year + 1) : thisYear;
  }

  Map<String, Object?> toJson() => {fieldDay: day, fieldMonth: month};

  @override
  bool operator ==(Object other) => other is Birthday && other.day == day && other.month == month;

  @override
  int get hashCode => Object.hash(day, month);

  @override
  String toString() => 'Birthday(<redacted>)';
}

/// Reads an optional birthday object at [key].
extension BirthdayReading on Map<String, Object?> {
  Birthday? readOptionalBirthday(String key) {
    final value = this[key];
    if (value == null) return null;
    if (value is Map<String, Object?>) return Birthday.fromJson(value);
    throw FormatException('Expected "$key" to be a birthday or null, got ${value.runtimeType}.');
  }
}
