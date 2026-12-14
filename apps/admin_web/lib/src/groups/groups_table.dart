import 'package:flutter/material.dart';
import 'package:jitan_core/jitan_core.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../l10n/admin_text_keys.dart';
import 'group_schedule_text.dart';

/// The Groups table (Figma `1685:2`), as Companies: name, employees and
/// schedule on thin lines. Only the exception is marked: an inactive group is
/// greyed and tagged. A row opens the group's page, with a › while hovered.
/// A phone keeps the name and the employees.
class GroupsTable extends StatelessWidget {
  const GroupsTable({super.key, required this.groups, required this.schedules, required this.onOpen});

  final List<GroupOverview> groups;
  final Map<int, GroupSchedule> schedules;

  /// A click on the row: the group's page.
  final ValueChanged<GroupOverview> onOpen;

  /// As Figma (460 / 240 / 400).
  static const _flex = [460, 240, 400];
  static const _flexPhone = [190, 120];

  @override
  Widget build(BuildContext context) {
    final t = TranslationScope.of(context);
    final phone = MediaQuery.sizeOf(context).width < JitanDimensions.phoneBreakpoint;
    final keys = [
      AdminTextKeys.groupsColumnName,
      AdminTextKeys.groupsColumnEmployees,
      if (!phone) AdminTextKeys.groupsColumnSchedule,
    ];
    return JitanSliverTable(
      minWidth: phone ? 0 : 760,
      onRowTap: (i) => onOpen(groups[i]),
      hoverChevron: true,
      divided: true,
      columns: [
        for (final (i, key) in keys.indexed) JitanTableColumn(label: t.t(key), flex: (phone ? _flexPhone : _flex)[i]),
      ],
      rowCount: groups.length,
      cells: (i) {
        final group = groups[i];
        final faded = !group.isActive;
        final schedule = schedules[group.id];
        final hasHours = schedule != null && groupHasOwnHours(schedule);
        return [
          Row(
            children: [
              JitanInitials(JitanInitials.lettersOf(group.name), faded: faded),
              const SizedBox(width: 12),
              Flexible(
                child: Text(
                  group.name,
                  overflow: TextOverflow.ellipsis,
                  style: JitanTextStyles.tableCellStrong.copyWith(
                    color: faded ? JitanColors.disabledText : JitanColors.ink,
                  ),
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
          Text(
            group.employeeCount == 0
                ? t.t(AdminTextKeys.groupsNoEmployees)
                : t.plural(AdminTextKeys.groupsEmployeeCount, group.employeeCount),
            overflow: TextOverflow.ellipsis,
            style: JitanTextStyles.tableCell.copyWith(
              color: faded || group.employeeCount == 0 ? JitanColors.disabledText : JitanColors.ink,
            ),
          ),
          if (!phone)
            Text(
              groupScheduleText(t, schedule),
              overflow: TextOverflow.ellipsis,
              style: JitanTextStyles.tableCell.copyWith(
                color: faded || !hasHours ? JitanColors.disabledText : JitanColors.inkMuted,
              ),
            ),
        ];
      },
    );
  }
}
