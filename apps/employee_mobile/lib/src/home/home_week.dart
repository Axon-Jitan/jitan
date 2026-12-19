import 'package:flutter/material.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../l10n/employee_text_keys.dart';
import '../period/period_text.dart';
import '../widgets/phone_widgets.dart';
import '../widgets/week_rings.dart';

/// "This week" on Home (Figma `1836:2`): the week's registered time against
/// its plan and a ring per day ([WeekRings]), the same numbers as Period's
/// week. A tap opens Period on the week.
class HomeWeek extends StatelessWidget {
  const HomeWeek({super.key, required this.week, required this.today, required this.onOpen});

  final MyPeriod week;
  final DateTime today;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final planned = week.plannedMinutes;
    return InkWell(
      onTap: onOpen,
      borderRadius: BorderRadius.circular(8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Expanded(child: Text(context.t(EmployeeTextKeys.todayThisWeek), style: JitanMobileTextStyles.label.copyWith(fontWeight: FontWeight.w400))),
              Text(
                PeriodText.duration(context, week.registeredMinutes),
                style: JitanMobileTextStyles.rowTitle.copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
              ),
              if (planned > 0) ...[
                const SizedBox(width: 6),
                Text(context.t(EmployeeTextKeys.todayWeekOf, args: {'hours': PeriodText.hours(context, planned)}), style: JitanMobileTextStyles.detail),
              ],
              const SizedBox(width: 12),
              const PhoneChevron(),
            ],
          ),
          WeekRings(days: week.days, today: today),
        ],
      ),
    );
  }
}
