import 'package:flutter/material.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../l10n/admin_text_keys.dart';

/// What HR's day went on (Figma `1914:3`, 2026-12-21), as the phone's
/// Period shows it: one thin bar, then a row per kind of work, or per project
/// on a day of one kind ([ActivityBreakdown.showsSplit]), the name on the
/// left and its time on the right. The numbers are the server's; travel is
/// never part of it (D46).
class TimeRecordDaySplit extends StatelessWidget {
  const TimeRecordDaySplit({super.key, required this.breakdown});

  final ActivityBreakdown breakdown;

  /// Projects past the third share one row.
  static const _shownProjects = 3;

  static const _kindColours = {
    WorkKind.client: JitanColors.ink,
    WorkKind.internal: JitanColors.radioBorder,
    WorkKind.other: JitanColors.warning,
  };

  static const _kindNames = {
    WorkKind.client: AdminTextKeys.activityClientWork,
    WorkKind.internal: AdminTextKeys.activityInternalWork,
    WorkKind.other: AdminTextKeys.activityOtherWork,
  };

  @override
  Widget build(BuildContext context) {
    final kinds = breakdown.workKinds;
    final parts = kinds.length > 1
        ? [for (final (kind, minutes) in kinds) (context.t(_kindNames[kind]!), minutes, _kindColours[kind]!)]
        : _projects(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          spacing: 3,
          children: [
            for (final (_, minutes, colour) in parts)
              Expanded(
                flex: minutes,
                child: Container(
                  height: 6,
                  decoration: BoxDecoration(color: colour, borderRadius: BorderRadius.circular(3)),
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        for (final (name, minutes, _) in parts)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Row(
              spacing: 12,
              children: [
                Expanded(
                  child: Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: JitanTextStyles.tableCell.copyWith(color: JitanColors.inkMuted),
                  ),
                ),
                Text(
                  context.t(
                    AdminTextKeys.timeRecordDayAwayValue,
                    args: {'hours': minutes ~/ 60, 'minutes': (minutes % 60).toString().padLeft(2, '0')},
                  ),
                  style: JitanTextStyles.tableCell.copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
                ),
              ],
            ),
          ),
      ],
    );
  }

  /// The projects, most time first, in one family of shades; a fourth and
  /// later share one row.
  List<(String, int, Color)> _projects(BuildContext context) {
    const shades = [JitanColors.ink, JitanColors.radioBorder, JitanColors.radioIdle];
    final projects = breakdown.projects;
    final shown = projects.length <= _shownProjects
        ? [for (final p in projects) (p.name, p.minutes)]
        : [
            for (final p in projects.take(_shownProjects - 1)) (p.name, p.minutes),
            (context.t(AdminTextKeys.activityOtherProjects), projects.skip(_shownProjects - 1).fold(0, (sum, p) => sum + p.minutes)),
          ];
    return [for (final (i, (name, minutes)) in shown.indexed) (name, minutes, shades[i])];
  }
}
