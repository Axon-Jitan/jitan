import 'package:flutter/material.dart';
import 'package:jitan_core/jitan_core.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../widgets/phone_widgets.dart';
import 'period_text.dart';

/// How a day stands in the month (Figma `1869:2`).
enum MonthDayMark {
  /// Today: the one dark disc.
  today,

  /// A day to look at: an amber ring and number.
  needsYou,

  /// Time was registered: a thin dark ring.
  worked,

  /// Nothing yet: only the number.
  plain,
}

/// The month on the page (product owner, 2026-12-19; Figma `1869:2`):
/// Monday first, a thin ring only on the days with time, so the month fills
/// as it goes; today is the dark disc, a day that needs the employee is
/// amber, and what is still to come is only its number. A tap opens a day.
class PeriodMonthCalendar extends StatelessWidget {
  const PeriodMonthCalendar({super.key, required this.days, required this.today, required this.onOpen});

  final List<MyPeriodDay> days;
  final DateTime today;
  final ValueChanged<MyPeriodDay> onOpen;

  static const _ring = 36.0;
  static const _ringWidth = 1.5;
  static const _rowHeight = 44.0;

  MonthDayMark markOf(MyPeriodDay d) {
    if (d.date == today) return MonthDayMark.today;
    if (d.needsAttention) return MonthDayMark.needsYou;
    return (d.registeredMinutes ?? 0) > 0 ? MonthDayMark.worked : MonthDayMark.plain;
  }

  @override
  Widget build(BuildContext context) {
    final lead = days.first.date.weekday - 1;
    final cells = <Widget>[for (var i = 0; i < lead; i++) const SizedBox.shrink(), for (final d in days) _cell(context, d)];
    while (cells.length % 7 != 0) {
      cells.add(const SizedBox.shrink());
    }
    return Column(
      spacing: 4,
      children: [
        Row(
          children: [
            for (var w = 1; w <= 7; w++)
              Expanded(
                child: SizedBox(
                  height: 24,
                  child: Center(
                    child: Text(
                      context.t(CommonTextKeys.weekdayShort[w - 1]).characters.first,
                      style: JitanMobileTextStyles.label.copyWith(fontSize: 12, color: w >= DateTime.saturday ? JitanColors.radioBorder : null),
                    ),
                  ),
                ),
              ),
          ],
        ),
        for (var row = 0; row < cells.length ~/ 7; row++)
          Row(
            children: [for (var c = 0; c < 7; c++) Expanded(child: SizedBox(height: _rowHeight, child: cells[row * 7 + c]))],
          ),
      ],
    );
  }

  Widget _cell(BuildContext context, MyPeriodDay d) {
    final mark = markOf(d);
    final weekend = d.date.weekday >= DateTime.saturday;
    final (ring, fill, number) = switch (mark) {
      MonthDayMark.today => (null, JitanColors.ink, JitanColors.surface),
      MonthDayMark.needsYou => (JitanColors.warning, null, JitanColors.warning),
      MonthDayMark.worked => (JitanColors.ink, null, JitanColors.ink),
      MonthDayMark.plain => (null, null, weekend ? JitanColors.radioBorder : JitanColors.inkMuted),
    };
    return InkWell(
      onTap: () => onOpen(d),
      customBorder: const CircleBorder(),
      child: Center(
        child: Container(
          width: _ring,
          height: _ring,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: fill,
            shape: BoxShape.circle,
            border: ring == null ? null : Border.all(color: ring, width: _ringWidth),
          ),
          child: Text(
            '${d.date.day}',
            style: JitanMobileTextStyles.rowText.copyWith(
              fontSize: 14,
              color: number,
              fontWeight: mark == MonthDayMark.today ? FontWeight.w600 : null,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ),
    );
  }
}

/// The days of the month that need the employee, one row each to tap
/// ("Wednesday 21 · Finish missing"), in place of a legend: the amber days
/// explain themselves here. Nothing when no day needs anything.
class PeriodNeedsYou extends StatelessWidget {
  const PeriodNeedsYou({super.key, required this.days, required this.onOpen});

  /// The month's days; only those that need the employee are shown.
  final List<MyPeriodDay> days;
  final ValueChanged<MyPeriodDay> onOpen;

  static List<MyPeriodDay> of(List<MyPeriodDay> days) => [
    for (final d in days)
      if (d.needsAttention) d,
  ];

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final d in of(days)) ...[
        const Divider(height: 1, thickness: 1, color: JitanColors.inputBorder),
        Semantics(
          button: true,
          child: InkWell(
            onTap: () => onOpen(d),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Row(
                spacing: 12,
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(color: JitanColors.warning, shape: BoxShape.circle),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 2,
                      children: [
                        Text(PeriodText.weekdayDay(context, d.date), style: JitanMobileTextStyles.rowTitle),
                        Text(PeriodText.dayValue(context, d), style: JitanMobileTextStyles.detail.copyWith(color: JitanColors.warning)),
                      ],
                    ),
                  ),
                  const PhoneChevron(),
                ],
              ),
            ),
          ),
        ),
      ],
    ],
  );
}
