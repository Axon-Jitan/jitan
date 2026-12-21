import 'package:flutter/material.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../l10n/employee_text_keys.dart';
import '../widgets/day_split_bar.dart';
import '../widgets/phone_widgets.dart';

/// How the day's work splits, on Home (Figma `1901:254`, 2026-12-21): a thin
/// bar and one line under it, the figures and "Whole day ›" to Period on
/// today. No heading.
class HomeDaySplit extends StatelessWidget {
  const HomeDaySplit({super.key, required this.breakdown, required this.onOpenDay});

  final ActivityBreakdown breakdown;

  /// "Whole day": Period on today.
  final VoidCallback onOpenDay;

  /// Worth showing: two or more kinds of work, or two or more projects.
  static bool shows(ActivityBreakdown b) => DaySplitBar.shows(b);

  /// The kinds with time in them.
  static List<(String, int, Color)> kindsOf(ActivityBreakdown b) => DaySplitBar.kindsOf(b);

  @override
  Widget build(BuildContext context) => DaySplitBar(
    breakdown: breakdown,
    compact: true,
    trailing: InkWell(
      onTap: onOpenDay,
      borderRadius: BorderRadius.circular(8),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 8,
        children: [
          Text(
            context.t(EmployeeTextKeys.todayWholeDay),
            style: JitanMobileTextStyles.detail.copyWith(color: JitanColors.ink, fontWeight: FontWeight.w500),
          ),
          const PhoneChevron(),
        ],
      ),
    ),
  );
}
