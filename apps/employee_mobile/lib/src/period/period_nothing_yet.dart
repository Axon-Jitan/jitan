import 'package:flutter/material.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../l10n/employee_text_keys.dart';
import 'day_clock.dart';
import 'day_total.dart';

/// Period → Day before anything is registered today (Figma `1900:214`,
/// `1900:436`, 2026-12-21): the quiet empty clock centred in the room, and
/// under it "Not started yet" with the day's plan, or "Nothing planned
/// today" on a day off. No button: Home stays the place to start.
class PeriodNothingYet extends StatelessWidget {
  const PeriodNothingYet({super.key, required this.today});

  final MyDay today;

  /// Between the clock and the words.
  static const _gap = 24.0;

  /// Smaller than this, the clock is left out on a very small phone.
  static const _smallestClock = 96.0;

  @override
  Widget build(BuildContext context) {
    final start = today.scheduledStart, finish = today.scheduledFinish;
    final planned = start != null && finish != null;
    final breakMinutes = today.breakMinutes ?? 0;
    final total = DayTotal(
      label: context.t(EmployeeTextKeys.todayWorkingRegistered),
      value: context.t(planned ? EmployeeTextKeys.periodNotStartedYet : EmployeeTextKeys.periodNothingPlannedToday),
      smallValue: true,
      centred: true,
      line: planned
          ? [
              context.t(EmployeeTextKeys.periodDayPlanned, args: {'range': '$start – $finish'}),
              if (breakMinutes > 0) context.t(EmployeeTextKeys.todayBreak, args: {'minutes': breakMinutes}),
            ].join(' · ')
          : context.t(EmployeeTextKeys.periodNoWorkPlanned),
    );
    return LayoutBuilder(
      builder: (context, room) {
        // The words keep their size; the clock takes what is left, up to
        // its own size.
        const words = 90.0;
        final clock = (room.maxHeight - words - _gap).clamp(0.0, DayClock.size);
        return Center(
          child: SingleChildScrollView(
            physics: const NeverScrollableScrollPhysics(),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (clock >= _smallestClock) ...[
                  SizedBox.square(dimension: clock, child: const FittedBox(child: DayClock.nothing())),
                  const SizedBox(height: _gap),
                ],
                total,
              ],
            ),
          ),
        );
      },
    );
  }
}
