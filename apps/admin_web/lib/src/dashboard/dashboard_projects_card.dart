import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../l10n/admin_text_keys.dart';
import 'dashboard_card.dart';
import 'dashboard_fold_header.dart';
import 'dashboard_text.dart';

/// Hours by project (Figma V10.3 `1787:493`): the hours worked on each
/// project in the period, most first, with how many people and their travel
/// for it, counted apart (D46). A row opens the project's report.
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

  @override
  State<DashboardProjectsCard> createState() => _DashboardProjectsCardState();
}

class _DashboardProjectsCardState extends State<DashboardProjectsCard> {
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final header = DashboardFoldHeader(
      title: context.t(AdminTextKeys.dashboardProjectsTitle),
      note: context.t(AdminTextKeys.dashboardProjectsNote),
      folded: widget.folded,
      onFold: widget.onFold,
    );
    final projects = widget.projects;
    final shown = _all ? projects : projects.take(DashboardProjectsCard.foldedRows).toList();
    final most = projects.fold(1, (m, p) => math.max(m, p.workedMinutes));
    return DashboardCard(
      padding: const EdgeInsets.fromLTRB(24, 20, 16, 16),
      child: widget.folded
          ? header
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                header,
                const SizedBox(height: 8),
                for (final project in shown) _row(context, project, most),
                if (projects.length > DashboardProjectsCard.foldedRows)
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: () => setState(() => _all = !_all),
                      style: TextButton.styleFrom(
                        foregroundColor: JitanColors.inkMuted,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        textStyle: DashboardCard.noteStyle.copyWith(fontWeight: FontWeight.w500),
                      ),
                      child: Text(
                        _all
                            ? context.t(AdminTextKeys.dashboardShowFewer)
                            : context.t(AdminTextKeys.dashboardSeeAll, args: {'count': DashboardText.number(projects.length)}),
                      ),
                    ),
                  ),
              ],
            ),
    );
  }

  static String _hours(BuildContext context, int minutes) =>
      context.t(AdminTextKeys.dashboardWholeHours, args: {'hours': DashboardText.number((minutes / 60).round())});

  Widget _row(BuildContext context, DashboardProject project, int most) {
    final people = context.tPlural(AdminTextKeys.dashboardProjectPeople, project.people);
    final note = project.travelMinutes == 0
        ? people
        : '$people · ${context.t(AdminTextKeys.dashboardProjectTravel, args: {'duration': _hours(context, project.travelMinutes)})}';
    final hours = _hours(context, project.workedMinutes);
    return Semantics(
      button: true,
      label: '${project.name}, $note, $hours',
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        hoverColor: JitanColors.tableHover,
        onTap: () => widget.onOpenProject(project.id),
        child: SizedBox(
          height: 48,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final nameWidth = constraints.maxWidth < 480 ? 140.0 : 200.0;
              return Row(
                children: [
                  SizedBox(
                    width: nameWidth,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          project.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: JitanTextStyles.tableCell.copyWith(fontWeight: FontWeight.w500),
                        ),
                        const SizedBox(height: 1),
                        Text(note, maxLines: 1, overflow: TextOverflow.ellipsis, style: DashboardCard.noteStyle.copyWith(fontSize: 12)),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: FractionallySizedBox(
                        widthFactor: math.max(0.01, project.workedMinutes / most),
                        child: Container(
                          height: 10,
                          decoration: BoxDecoration(color: JitanColors.ink, borderRadius: BorderRadius.circular(3)),
                        ),
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 72,
                    child: Text(
                      hours,
                      textAlign: TextAlign.right,
                      maxLines: 1,
                      style: JitanTextStyles.tableCell.copyWith(fontWeight: FontWeight.w600),
                    ),
                  ),
                  const SizedBox(width: 4),
                  const Icon(Icons.chevron_right, size: 16, color: JitanColors.inkMuted),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
