import 'package:flutter/material.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../l10n/employee_text_keys.dart';
import '../today/today_text.dart';
import '../widgets/phone_widgets.dart';

/// "Today" on Home (Figma `1836:2`): how the worked time splits, as one
/// slim bar with its numbers under it, and the way to the whole day. By kind
/// of work when there are two or more kinds (amber only for other work);
/// otherwise by project when the day went to two or more projects (rows: the
/// name and its time). Nothing when the split says nothing new. Travel is
/// never part of it (D46).
class HomeDaySplit extends StatelessWidget {
  const HomeDaySplit({super.key, required this.breakdown, required this.onOpenDay});

  final ActivityBreakdown breakdown;

  /// "See the whole day": Period on today.
  final VoidCallback onOpenDay;

  /// Projects past the third share one grey part.
  static const _shownProjects = 3;

  /// The kinds with time in them.
  static List<(String, int, Color)> kindsOf(ActivityBreakdown b) => [
    (EmployeeTextKeys.activityClientWork, b.clientMinutes, JitanColors.ink),
    (EmployeeTextKeys.activityInternal, b.internalMinutes, JitanColors.radioBorder),
    (EmployeeTextKeys.activityOtherWork, b.otherMinutes, JitanColors.warning),
  ].where((p) => p.$2 > 0).toList();

  /// Worth a card: two or more kinds of work, or two or more projects.
  static bool shows(ActivityBreakdown b) => kindsOf(b).length > 1 || b.projects.length > 1;

  @override
  Widget build(BuildContext context) {
    final kinds = kindsOf(breakdown);
    final byKind = kinds.length > 1;
    final segments = byKind ? [for (final (_, minutes, color) in kinds) (minutes, color)] : _projectSegments();
    return Column(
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
        // Fills from left to right when Home opens.
        TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOutCubic,
          builder: (context, t, child) => ClipRect(
            child: Align(alignment: Alignment.centerLeft, widthFactor: t, child: child),
          ),
          child: Row(
            spacing: 2,
            children: [
              for (final (minutes, color) in segments)
                Expanded(
                  flex: minutes,
                  child: Container(
                    height: 6,
                    decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3)),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        if (byKind) _kindColumns(context, kinds) else _projectRows(context),
      ],
    );
  }

  /// "Client work 3h 05m … Internal work 1h 13m", spread across the page.
  Widget _kindColumns(BuildContext context, List<(String, int, Color)> kinds) => Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    spacing: 12,
    children: [
      for (final (key, minutes, _) in kinds)
        Flexible(
          child: Text(
            context.t(EmployeeTextKeys.todaySplitPart, args: {'what': context.t(key), 'time': TodayText.duration(context, minutes)}),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: JitanMobileTextStyles.detail.copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
          ),
        ),
    ],
  );

  /// The projects, most time first; a fourth and later share one line.
  List<(String, int)> _projectLines(BuildContext context) {
    final projects = breakdown.projects;
    if (projects.length <= _shownProjects) return [for (final p in projects) (p.name, p.minutes)];
    final rest = projects.skip(_shownProjects - 1).fold(0, (sum, p) => sum + p.minutes);
    return [
      for (final p in projects.take(_shownProjects - 1)) (p.name, p.minutes),
      (context.t(EmployeeTextKeys.activityOtherProjects), rest),
    ];
  }

  /// One family of shades: ink, then lighter greys.
  List<(int, Color)> _projectSegments() {
    const shades = [JitanColors.ink, JitanColors.radioBorder, JitanColors.radioIdle];
    final projects = breakdown.projects;
    final shown = projects.length <= _shownProjects
        ? [for (final p in projects) p.minutes]
        : [
            for (final p in projects.take(_shownProjects - 1)) p.minutes,
            projects.skip(_shownProjects - 1).fold(0, (sum, p) => sum + p.minutes),
          ];
    return [for (final (i, minutes) in shown.indexed) (minutes, shades[i])];
  }

  /// "P-0990 Clean the workshop · 3h 10m", in the bar's order.
  Widget _projectRows(BuildContext context) => Column(
    spacing: 4,
    children: [
      for (final (name, minutes) in _projectLines(context))
        Row(
          spacing: 12,
          children: [
            Expanded(
              child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: JitanMobileTextStyles.detail),
            ),
            Text(TodayText.duration(context, minutes), style: _number),
          ],
        ),
    ],
  );

  static final _number = JitanMobileTextStyles.detail.copyWith(color: JitanColors.ink, fontFeatures: const [FontFeature.tabularFigures()]);
}
