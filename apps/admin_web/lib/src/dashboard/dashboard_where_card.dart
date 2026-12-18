import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../l10n/admin_text_keys.dart';
import 'dashboard_card.dart';
import 'dashboard_hairline.dart';
import 'dashboard_text.dart';

/// Where hours were worked (Figma V11 `1799:2`): the period's registered
/// hours on projects, as Hours by project counts them, and the rest. Jitan
/// knows a project from its activities (D44); it does not guess where the
/// rest was worked, so that is "Not on a project". Travel is counted apart
/// (D46). Shown beside Hours by project, so only when a project has hours.
class DashboardWhereCard extends StatelessWidget {
  const DashboardWhereCard({super.key, required this.dashboard});

  final Dashboard dashboard;

  /// Hours on projects and the rest; `null` when there is nothing to split.
  static (int, int)? splitOf(Dashboard dashboard) {
    final onProjects = dashboard.projects.fold(0, (sum, p) => sum + p.workedMinutes);
    if (onProjects == 0) return null;
    return (onProjects, math.max(0, dashboard.registeredMinutes - onProjects));
  }

  @override
  Widget build(BuildContext context) {
    final (onProjects, rest) = splitOf(dashboard) ?? (0, 0);
    final total = onProjects + rest;
    return DashboardCard(
      padding: const EdgeInsets.fromLTRB(28, 24, 28, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(context.t(AdminTextKeys.dashboardWhereTitle), style: DashboardCard.titleStyle),
          ),
          const SizedBox(height: 12),
          _row(context, context.t(AdminTextKeys.dashboardWhereProjects), onProjects, total),
          _row(context, context.t(AdminTextKeys.dashboardWhereOther), rest, total),
          const SizedBox(height: 8),
          Text(
            context.t(AdminTextKeys.dashboardWhereNote),
            style: DashboardCard.noteStyle.copyWith(fontSize: 12, color: JitanColors.ink.withValues(alpha: 0.4)),
          ),
        ],
      ),
    );
  }

  Widget _row(BuildContext context, String name, int minutes, int total) {
    final hours = DashboardText.hours(context, minutes);
    final percent = context.t(
      AdminTextKeys.dashboardPercent,
      args: {'percent': DashboardText.number(total == 0 ? 0 : (minutes * 100 / total).round())},
    );
    return Semantics(
      label: '$name, $hours, $percent',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 8,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Expanded(child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: JitanTextStyles.tableCell)),
                const SizedBox(width: 8),
                Text(hours, style: DashboardCard.noteStyle.copyWith(fontSize: 12, color: JitanColors.ink.withValues(alpha: 0.45))),
                const SizedBox(width: 8),
                Text(percent, style: JitanTextStyles.tableCell.copyWith(fontWeight: FontWeight.w500)),
              ],
            ),
            DashboardShareBar(share: total == 0 ? 0 : minutes / total),
          ],
        ),
      ),
    );
  }
}
