import 'package:flutter/material.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import 'package:jitan_core/jitan_core.dart';

import '../l10n/admin_text_keys.dart';
import 'project_text.dart';

/// The Projects table (Figma `HR / Projects V3` `1705:2`), on thin lines as
/// Companies: project, place and last used. Only the exception is marked: an
/// inactive project is greyed and tagged after its name. A row opens the
/// project, with a › while hovered. A phone keeps the project.
class ProjectsTable extends StatelessWidget {
  const ProjectsTable({super.key, required this.projects, required this.now, required this.onOpen});

  final List<ProjectSummary> projects;
  final DateTime now;
  final ValueChanged<ProjectSummary> onOpen;

  /// As Figma (520 / 300 / 300).
  static const _flex = [520, 300, 300];
  static const _flexPhone = [1];

  @override
  Widget build(BuildContext context) {
    final t = TranslationScope.of(context);
    final phone = MediaQuery.sizeOf(context).width < JitanDimensions.phoneBreakpoint;
    final keys = [
      AdminTextKeys.projectColumnProject,
      if (!phone) ...[AdminTextKeys.projectColumnPlace, AdminTextKeys.projectColumnLastUsed],
    ];
    return JitanSliverTable(
      minWidth: phone ? 0 : 760,
      onRowTap: (i) => onOpen(projects[i]),
      hoverChevron: true,
      divided: true,
      columns: [
        for (final (i, key) in keys.indexed) JitanTableColumn(label: t.t(key), flex: (phone ? _flexPhone : _flex)[i]),
      ],
      rowCount: projects.length,
      cells: (i) {
        final project = projects[i];
        final faded = !project.isActive;
        final color = faded ? JitanColors.disabledText : JitanColors.ink;
        return [
          Row(
            children: [
              Flexible(
                child: Text(
                  project.fullName,
                  overflow: TextOverflow.ellipsis,
                  style: JitanTextStyles.tableCellStrong.copyWith(color: color),
                ),
              ),
              if (faded) ...[
                const SizedBox(width: 10),
                DecoratedBox(
                  decoration: BoxDecoration(color: JitanColors.inputFill, borderRadius: BorderRadius.circular(6)),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    child: Text(
                      t.t(CommonTextKeys.statusInactive),
                      style: JitanTextStyles.tableCell.copyWith(
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: JitanColors.inkMuted,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
          if (!phone) ...[
            Text(
              ProjectText.place(context, project),
              overflow: TextOverflow.ellipsis,
              style: JitanTextStyles.tableCell.copyWith(color: color),
            ),
            Text(
              ProjectText.lastUsed(context, project.lastUsed, now),
              overflow: TextOverflow.ellipsis,
              style: JitanTextStyles.tableCell.copyWith(color: JitanColors.inkMuted),
            ),
          ],
        ];
      },
    );
  }
}
