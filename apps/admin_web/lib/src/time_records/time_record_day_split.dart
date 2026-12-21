import 'package:flutter/material.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../l10n/admin_text_keys.dart';

/// What HR's day went on (Figma `1914:3`, 2026-12-21), as the phone's
/// Period shows it, without its bar, beside the total (product owner,
/// 2026-12-21; Figma `1918:2`): a row per kind of work, or per project
/// on a day of one kind ([ActivityBreakdown.showsSplit]), the name on the
/// left and its time on the right. The numbers are the server's; travel is
/// never part of it (D46).
class TimeRecordDaySplit extends StatelessWidget {
  const TimeRecordDaySplit({super.key, required this.breakdown});

  final ActivityBreakdown breakdown;

  /// Projects past the third share one row.
  static const _shownProjects = 3;

  static const _kindNames = {
    WorkKind.client: AdminTextKeys.activityClientWork,
    WorkKind.internal: AdminTextKeys.activityInternalWork,
    WorkKind.other: AdminTextKeys.activityOtherWork,
  };

  @override
  Widget build(BuildContext context) {
    final kinds = breakdown.workKinds;
    final parts = kinds.length > 1
        ? [for (final (kind, minutes) in kinds) (context.t(_kindNames[kind]!), minutes)]
        : _projects(context);
    final name = JitanTextStyles.tableCell.copyWith(color: JitanColors.inkMuted);
    final time = JitanTextStyles.tableCell.copyWith(
      color: JitanColors.ink,
      fontWeight: FontWeight.w500,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    // Spread from the top line to the bottom one when beside the total
    // (Figma `1918:2`); a long project name wraps, never cut.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        for (final (label, minutes) in parts)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(text: label, style: name),
                  const TextSpan(text: '  '),
                  TextSpan(text: _time(context, minutes), style: time),
                ],
              ),
            ),
          ),
      ],
    );
  }

  /// "34m" under an hour, "1h 21m" from an hour on.
  static String _time(BuildContext context, int minutes) => minutes < 60
      ? context.t(AdminTextKeys.timeRecordsCellMinutes, args: {'minutes': minutes})
      : context.t(
          AdminTextKeys.timeRecordDayAwayValue,
          args: {'hours': minutes ~/ 60, 'minutes': (minutes % 60).toString().padLeft(2, '0')},
        );

  /// The projects, most time first; a fourth and later share one row.
  List<(String, int)> _projects(BuildContext context) {
    final projects = breakdown.projects;
    final shown = projects.length <= _shownProjects
        ? [for (final p in projects) (p.name, p.minutes)]
        : [
            for (final p in projects.take(_shownProjects - 1)) (p.name, p.minutes),
            (context.t(AdminTextKeys.activityOtherProjects), projects.skip(_shownProjects - 1).fold(0, (sum, p) => sum + p.minutes)),
          ];
    return shown;
  }
}
