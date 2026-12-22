import 'package:flutter/material.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../l10n/employee_text_keys.dart';
import '../period/period_stamps.dart';
import '../period/period_widgets.dart';

/// Beside Home on a tablet (Figma `1919:82`, product owner 2026-12-22):
/// today's timeline, as Period shows it, and This week under it when held
/// sideways. Nothing of its own: the same stamps and week as on the phone.
class HomeDayPane extends StatelessWidget {
  const HomeDayPane({super.key, required this.day, required this.activities, required this.now, this.week});

  final MyDay day;
  final List<ActivityEntry> activities;
  final DateTime now;

  /// This week, or `null` where it stays on Home's own column.
  final Widget? week;

  @override
  Widget build(BuildContext context) {
    final stamps = PeriodStamps.of(
      context,
      day: day.day,
      activities: activities,
      breakStart: day.breakStart,
      breakMinutes: day.breakMinutes,
      now: '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}',
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (stamps.isEmpty) ...[
          Text(context.t(EmployeeTextKeys.todayToday), style: JitanMobileTextStyles.label),
          const SizedBox(height: 12),
          Text(context.t(EmployeeTextKeys.periodNothingToday), style: JitanMobileTextStyles.pageSubtitle),
        ] else
          PeriodTimeline(stamps: stamps, label: EmployeeTextKeys.todayToday),
        if (week case final week?) ...[const SizedBox(height: 40), week],
      ],
    );
  }
}
