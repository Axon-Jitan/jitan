import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../l10n/admin_text_keys.dart';
import 'dashboard_card.dart';
import 'dashboard_fold_header.dart';
import 'dashboard_hairline.dart';
import 'dashboard_tap_row.dart';
import 'dashboard_text.dart';

/// Hours by project (Figma V11 `1799:2`, first V10.5): a quiet table of the projects
/// worked on in the period, most hours first: each with how many people and
/// their travel, counted apart (D46), its share of the hours on a hairline
/// bar, and its hours. The total sits in the heading. A row opens the
/// project's report.
class DashboardProjectsCard extends StatefulWidget {
  const DashboardProjectsCard({
    super.key,
    required this.projects,
    required this.folded,
    required this.onFold,
    required this.onOpenProject,
  });

  final List<DashboardProject> projects;
  final bool folded;
  final ValueChanged<bool> onFold;
  final ValueChanged<int> onOpenProject;

  /// Rows shown until See all.
  static const foldedRows = 5;

  /// From this width a row shows its share bar (Figma V11: beside Where
  /// hours were worked the card is narrower).
  static const _barFrom = 560.0;

  @override
  State<DashboardProjectsCard> createState() => _DashboardProjectsCardState();
}

class _DashboardProjectsCardState extends State<DashboardProjectsCard> {
  bool _all = false;

  static const _barWidth = 160.0;

  static String _hours(BuildContext context, int minutes) =>
      context.t(AdminTextKeys.dashboardWholeHours, args: {'hours': DashboardText.number((minutes / 60).round())});

  @override
  Widget build(BuildContext context) {
    final projects = widget.projects;
    final total = projects.fold(0, (sum, p) => sum + p.workedMinutes);
    final most = projects.fold(1, (m, p) => math.max(m, p.workedMinutes));
    final header = DashboardFoldHeader(
      title: context.t(AdminTextKeys.dashboardProjectsTitle),
      note: context.t(AdminTextKeys.dashboardProjectsNote),
      folded: widget.folded,
      onFold: widget.onFold,
      noteBelow: true,
      trailing: Text(
        context.t(
          AdminTextKeys.dashboardProjectsTotal,
          args: {'hours': _hours(context, total), 'projects': context.tPlural(AdminTextKeys.dashboardProjectCount, projects.length)},
        ),
        style: DashboardCard.noteStyle,
      ),
    );
    final shown = _all ? projects : projects.take(DashboardProjectsCard.foldedRows).toList();
    return DashboardCard(
      padding: const EdgeInsets.fromLTRB(28, 24, 20, 16),
      child: widget.folded
          ? header
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                header,
                const SizedBox(height: 16),
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final bar = constraints.maxWidth >= DashboardProjectsCard._barFrom;
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final project in shown) ...[
                            const DashboardHairline(),
                            _row(context, project, total: total, most: most, bar: bar),
                          ],
                          const DashboardHairline(),
                        ],
                      );
                    },
                  ),
                ),
                if (projects.length > DashboardProjectsCard.foldedRows)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton(
                      onPressed: () => setState(() => _all = !_all),
                      style: TextButton.styleFrom(
                        foregroundColor: JitanColors.inkMuted,
                        padding: EdgeInsets.zero,
                        textStyle: DashboardCard.noteStyle.copyWith(fontWeight: FontWeight.w500),
                      ),
                      child: Text(
                        _all
                            ? context.t(AdminTextKeys.dashboardShowFewer)
                            : context.t(AdminTextKeys.dashboardSeeAll, args: {'count': DashboardText.number(projects.length)}),
                      ),
                    ),
                  )
                else
                  const SizedBox(height: 8),
              ],
            ),
    );
  }

  Widget _row(BuildContext context, DashboardProject project, {required int total, required int most, required bool bar}) {
    final people = context.tPlural(AdminTextKeys.dashboardProjectPeople, project.people);
    final note = project.travelMinutes == 0
        ? people
        : '$people · ${context.t(AdminTextKeys.dashboardProjectTravel, args: {'duration': _hours(context, project.travelMinutes)})}';
    final hours = _hours(context, project.workedMinutes);
    final percent = context.t(
      AdminTextKeys.dashboardPercent,
      args: {'percent': DashboardText.number(total == 0 ? 0 : (project.workedMinutes * 100 / total).round())},
    );
    final figures = JitanTextStyles.tableCell.copyWith(fontFeatures: const [FontFeature.tabularFigures()]);
    return Semantics(
      button: true,
      label: '${project.name}, $note, $hours, $percent',
      excludeSemantics: true,
      child: DashboardTapRow(
        onTap: () => widget.onOpenProject(project.id),
        child: SizedBox(
          height: 64,
          child: Row(
            spacing: 24,
            children: [
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 3,
                  children: [
                    Text(project.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: JitanTextStyles.tableCell),
                    Text(
                      note,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: DashboardCard.noteStyle.copyWith(fontSize: 12, color: JitanColors.ink.withValues(alpha: 0.45)),
                    ),
                  ],
                ),
              ),
              if (bar) SizedBox(width: _barWidth, child: DashboardShareBar(share: project.workedMinutes / most)),
              SizedBox(
                width: 44,
                child: Text(
                  percent,
                  textAlign: TextAlign.right,
                  style: figures.copyWith(fontSize: 13, color: JitanColors.ink.withValues(alpha: 0.45)),
                ),
              ),
              SizedBox(
                width: 64,
                child: Text(hours, textAlign: TextAlign.right, style: figures.copyWith(fontWeight: FontWeight.w500)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
