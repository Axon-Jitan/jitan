import 'package:flutter/material.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../l10n/employee_text_keys.dart';
import '../widgets/day_split_bar.dart';
import '../widgets/phone_widgets.dart';

/// "Today" on Home (Figma `1836:2`): how the worked time splits
/// ([DaySplitBar]), and the way to the whole day.
class HomeDaySplit extends StatelessWidget {
  const HomeDaySplit({super.key, required this.breakdown, required this.onOpenDay});

  final ActivityBreakdown breakdown;

  /// "See the whole day": Period on today.
  final VoidCallback onOpenDay;

  /// Worth showing: two or more kinds of work, or two or more projects.
  static bool shows(ActivityBreakdown b) => DaySplitBar.shows(b);

  /// The kinds with time in them.
  static List<(String, int, Color)> kindsOf(ActivityBreakdown b) => DaySplitBar.kindsOf(b);

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        children: [
          Expanded(child: Text(context.t(EmployeeTextKeys.todayToday), style: JitanMobileTextStyles.detail)),
          InkWell(
            onTap: onOpenDay,
            borderRadius: BorderRadius.circular(8),
            child: Row(
              spacing: 8,
              children: [
                Text(
                  context.t(EmployeeTextKeys.todaySeeWholeDay),
                  style: JitanMobileTextStyles.detail.copyWith(color: JitanColors.ink, fontWeight: FontWeight.w500),
                ),
                const PhoneChevron(),
              ],
            ),
          ),
        ],
      ),
      const SizedBox(height: 12),
      DaySplitBar(breakdown: breakdown),
    ],
  );
}
