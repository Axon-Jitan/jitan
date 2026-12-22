import 'package:flutter/material.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../l10n/employee_text_keys.dart';
import '../today/today_text.dart';

/// How a day's worked time splits (Figma `1836:2`, `1854:2`): one slim bar
/// with its numbers under it, on Home and on the whole day. By kind of work
/// when there are two or more kinds (amber only for other work); otherwise
/// by project when the day went to two or more projects (rows: the name and
/// its time). Travel is never part of it (D46). The numbers are the
/// server's.
///
/// [compact] is Home's (Figma `1901:254`): a 4 bar, the kinds on one line
/// ("Client 3h 05m · Internal 1h 13m") with [trailing] at its end; by
/// project the rows, then [trailing] at the right. On Period, two kinds are
/// spread across one line. Three kinds are rows like the projects, so no time
/// is cut off on a phone: on Period (Figma `1912:115`, 2026-12-21) and on
/// Home, [trailing] under them (Figma `1921:3`, 2026-12-22).
class DaySplitBar extends StatelessWidget {
  const DaySplitBar({super.key, required this.breakdown, this.compact = false, this.trailing});

  final ActivityBreakdown breakdown;
  final bool compact;
  final Widget? trailing;

  /// The bar's thickness on the page.
  double get barHeight => compact ? 4 : 6;

  /// Projects past the third share one grey part.
  static const _shownProjects = 3;

  /// The kinds with time in them.
  static List<(String, int, Color)> kindsOf(ActivityBreakdown b) => [
    (EmployeeTextKeys.activityClientWork, b.clientMinutes, JitanColors.ink),
    (EmployeeTextKeys.activityInternal, b.internalMinutes, JitanColors.radioBorder),
    (EmployeeTextKeys.activityOtherWork, b.otherMinutes, JitanColors.warning),
  ].where((p) => p.$2 > 0).toList();

  /// Worth showing: two or more kinds of work, or two or more projects
  /// (the rule HR's day uses too, [ActivityBreakdown.showsSplit]).
  static bool shows(ActivityBreakdown b) => b.showsSplit;

  @override
  Widget build(BuildContext context) {
    final kinds = kindsOf(breakdown);
    final byKind = kinds.length > 1;
    // Two kinds fit one line; three, or projects, are rows.
    final asRows = !byKind || kinds.length > 2;
    final segments = byKind ? [for (final (_, minutes, color) in kinds) (minutes, color)] : _projectSegments();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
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
                    height: barHeight,
                    decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(barHeight / 2)),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        if (!asRows && compact)
          _kindLine(context, kinds)
        else if (!asRows)
          _kindColumns(context, kinds)
        else if (byKind)
          _rows(context, [for (final (key, minutes, _) in kinds) (context.t(key), minutes)])
        else
          _rows(context, _projectLines(context)),
        if (asRows && trailing != null) ...[const SizedBox(height: 8), Align(alignment: Alignment.centerRight, child: trailing)],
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

  /// "Client 3h 05m · Internal 1h 13m" and [trailing], on one line.
  Widget _kindLine(BuildContext context, List<(String, int, Color)> kinds) {
    final spans = <InlineSpan>[];
    for (final (i, (key, minutes, _)) in kinds.indexed) {
      if (i > 0) spans.add(const TextSpan(text: ' · '));
      spans
        ..add(TextSpan(text: '${context.t(_shortName[key] ?? key)} '))
        ..add(TextSpan(text: TodayText.duration(context, minutes), style: const TextStyle(color: JitanColors.ink, fontWeight: FontWeight.w500)));
    }
    return Row(
      spacing: 12,
      children: [
        Expanded(
          child: Text.rich(
            TextSpan(children: spans),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: JitanMobileTextStyles.detail.copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
          ),
        ),
        ?trailing,
      ],
    );
  }

  /// The short names on Home's one line.
  static const _shortName = {
    EmployeeTextKeys.activityClientWork: EmployeeTextKeys.todaySplitClient,
    EmployeeTextKeys.activityInternal: EmployeeTextKeys.todaySplitInternal,
    EmployeeTextKeys.activityOtherWork: EmployeeTextKeys.todaySplitOther,
  };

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

  /// "P-0990 Clean the workshop · 3h 10m" or "Other work · 2h 12m", in the
  /// bar's order.
  Widget _rows(BuildContext context, List<(String, int)> lines) => Column(
    spacing: 4,
    children: [
      for (final (name, minutes) in lines)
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
