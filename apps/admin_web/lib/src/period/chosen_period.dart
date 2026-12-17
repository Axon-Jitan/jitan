import 'package:jitan_models/jitan_models.dart';

import '../l10n/admin_text_keys.dart';

/// The picker's shortcuts, in Figma's order (`1475:16`).
enum PeriodPreset {
  today(AdminTextKeys.periodToday),
  yesterday(AdminTextKeys.periodYesterday),
  last7Days(AdminTextKeys.periodLast7Days),
  last30Days(AdminTextKeys.periodLast30Days),
  thisMonth(AdminTextKeys.periodThisMonth),
  lastMonth(AdminTextKeys.periodLastMonth),
  thisYear(AdminTextKeys.periodThisYear),
  custom(AdminTextKeys.periodCustom);

  const PeriodPreset(this.labelKey);

  final String labelKey;
}

/// The chosen days, both included, as local dates: the Dashboard's and
/// Reports' period (Figma `1475:16`).
class ChosenPeriod {
  const ChosenPeriod(this.preset, this.from, this.to);

  /// [preset] as of [today]; `custom` keeps the last seven days as a start.
  factory ChosenPeriod.of(PeriodPreset preset, DateTime today) {
    final day = DateTime(today.year, today.month, today.day);
    DateTime back(int days) => DateTime(day.year, day.month, day.day - days);
    return switch (preset) {
      PeriodPreset.today => ChosenPeriod(preset, day, day),
      PeriodPreset.yesterday => ChosenPeriod(preset, back(1), back(1)),
      PeriodPreset.last30Days => ChosenPeriod(preset, back(29), day),
      PeriodPreset.thisMonth => ChosenPeriod(preset, DateTime(day.year, day.month), day),
      PeriodPreset.lastMonth => ChosenPeriod(preset, DateTime(day.year, day.month - 1), DateTime(day.year, day.month, 0)),
      PeriodPreset.thisYear => ChosenPeriod(preset, DateTime(day.year), day),
      PeriodPreset.last7Days || PeriodPreset.custom => ChosenPeriod(preset, back(6), day),
    };
  }

  /// What [encode] wrote, as of [today]; [byDefault] when there is nothing
  /// usable. A shortcut stays a shortcut, so "Last 7 days" keeps moving on.
  factory ChosenPeriod.decode(String? value, DateTime today, {PeriodPreset byDefault = PeriodPreset.last7Days}) {
    final fallback = ChosenPeriod.of(byDefault, today);
    if (value == null) return fallback;
    final parts = value.split(':');
    if (parts case [final from, final to]) {
      final first = DateTime.tryParse(from), last = DateTime.tryParse(to);
      if (first == null || last == null) return fallback;
      final period = ChosenPeriod(PeriodPreset.custom, first, last);
      return period.isValid(today) ? period : fallback;
    }
    for (final preset in PeriodPreset.values) {
      if (preset.name == value && preset != PeriodPreset.custom) return ChosenPeriod.of(preset, today);
    }
    return fallback;
  }

  final PeriodPreset preset;
  final DateTime from;
  final DateTime to;

  /// Not reversed, no future days, and not longer than the server takes.
  bool isValid(DateTime today) =>
      !to.isBefore(from) &&
      !to.isAfter(DateTime(today.year, today.month, today.day)) &&
      DateTime.utc(to.year, to.month, to.day).difference(DateTime.utc(from.year, from.month, from.day)).inDays < Dashboard.maxDays;

  /// The period just before ([forward] `false`) or after this one, for the
  /// ‹ › beside the period (Figma `1766:2`): a whole month steps by months
  /// (this month's days so far count as the month), a whole year by years,
  /// any other period by its own number of days. A shortcut it lands on is
  /// named so ("Yesterday" ‹ is the day before, › is "Today"). `null` when
  /// that would begin after [today].
  ChosenPeriod? stepped({required bool forward, required DateTime today}) {
    final day = DateTime(today.year, today.month, today.day);
    final step = forward ? 1 : -1;
    DateTime last(DateTime first, DateTime end) => end.isAfter(day) ? day : end;
    final (DateTime first, DateTime end) = switch (this) {
      _ when from.month == 1 && from.day == 1 && (to == DateTime(from.year, 12, 31) || (to == day && from.year == day.year)) => (
        DateTime(from.year + step),
        DateTime(from.year + step, 12, 31),
      ),
      _ when from.day == 1 && (to == DateTime(from.year, from.month + 1, 0) || (to == day && from.month == day.month && from.year == day.year)) => (
        DateTime(from.year, from.month + step),
        DateTime(from.year, from.month + step + 1, 0),
      ),
      _ => (
        DateTime(from.year, from.month, from.day + step * _days),
        DateTime(to.year, to.month, to.day + step * _days),
      ),
    };
    if (first.isAfter(day)) return null;
    final next = ChosenPeriod(PeriodPreset.custom, first, last(first, end));
    for (final preset in PeriodPreset.values) {
      if (preset == PeriodPreset.custom) continue;
      final named = ChosenPeriod.of(preset, day);
      if (named.from == next.from && named.to == next.to) return named;
    }
    return next;
  }

  int get _days =>
      DateTime.utc(to.year, to.month, to.day).difference(DateTime.utc(from.year, from.month, from.day)).inDays + 1;

  String encode() =>
      preset == PeriodPreset.custom ? '${TimeRecordDay.dateText(from)}:${TimeRecordDay.dateText(to)}' : preset.name;
}
