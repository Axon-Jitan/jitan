import 'package:flutter/material.dart';
import 'package:jitan_core/jitan_core.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../l10n/admin_text_keys.dart';
import '../schedules/schedule_summary_text.dart';
import 'group_schedule_text.dart';

/// The Groups table (Figma `HR / Groups V4 — the list, with work hours`
/// `1735:2`; phone `1736:920`), as Companies: name, employees, work hours and
/// break on thin lines. Only the exceptions are marked: an inactive group is
/// greyed and tagged, and one whose employees have different hours is tagged
/// after its name. A row opens the group's page, with a › while hovered.
/// A phone keeps the name and the hours.
class GroupsTable extends StatelessWidget {
  const GroupsTable({super.key, required this.groups, required this.schedules, required this.onOpen});

  final List<GroupOverview> groups;
  final Map<int, GroupSchedule> schedules;

  /// A click on the row: the group's page.
  final ValueChanged<GroupOverview> onOpen;

  /// As Figma (360 / 220 / 320 / 200).
  static const _flex = [360, 220, 320, 200];
  static const _flexPhone = [195, 135];

  @override
  Widget build(BuildContext context) {
    final t = TranslationScope.of(context);
    final phone = MediaQuery.sizeOf(context).width < JitanDimensions.phoneBreakpoint;
    final keys = [
      AdminTextKeys.groupsColumnName,
      if (!phone) AdminTextKeys.groupsColumnEmployees,
      AdminTextKeys.groupsColumnHours,
      if (!phone) AdminTextKeys.groupsColumnBreak,
    ];
    return JitanSliverTable(
      minWidth: phone ? 0 : 860,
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
        final differs = schedule?.status == GroupScheduleStatus.employeesDiffer;
        final variant = schedule?.status == GroupScheduleStatus.configured ? schedule!.variants.single : null;
        final breaks = {for (final b in variant?.breaks ?? const <BreakSchedule>[]) b.lengthMinutes};
        return [
          Row(
            children: [
              Flexible(
                child: Text(
                  group.name,
                  overflow: TextOverflow.ellipsis,
                  style: JitanTextStyles.tableCellStrong.copyWith(
                    color: faded ? JitanColors.disabledText : JitanColors.ink,
                  ),
                ),
              ),
              if (faded)
                _tag(t.t(CommonTextKeys.statusInactive), JitanColors.inputFill, JitanColors.inkMuted)
              else if (differs)
                _tag(t.t(AdminTextKeys.groupsScheduleDiffer), JitanColors.warningSurface, JitanColors.warning),
            ],
          ),
          if (!phone)
            Text(
              group.employeeCount == 0
                  ? t.t(AdminTextKeys.groupsNoEmployees)
                  : t.plural(AdminTextKeys.groupsEmployeeCount, group.employeeCount),
              overflow: TextOverflow.ellipsis,
              style: JitanTextStyles.tableCell.copyWith(
                color: faded || group.employeeCount == 0 ? JitanColors.disabledText : JitanColors.ink,
              ),
            ),
          Text(
            // The tag says "Different hours"; the column then stays empty.
            differs
                ? ''
                : phone
                ? (hasHours ? workHoursText(t, variant!) : t.t(AdminTextKeys.groupsHoursNoneShort))
                : groupScheduleText(t, schedule),
            overflow: TextOverflow.ellipsis,
            style: JitanTextStyles.tableCell.copyWith(color: faded || !hasHours ? JitanColors.disabledText : JitanColors.ink),
          ),
          if (!phone)
            Text(
              switch (breaks.length) {
                0 => '',
                1 => t.t(AdminTextKeys.scheduleBreakMinutes, args: {'minutes': breaks.single}),
                _ => breaksSummary(t, variant!),
              },
              overflow: TextOverflow.ellipsis,
              style: JitanTextStyles.tableCell.copyWith(color: faded ? JitanColors.disabledText : JitanColors.ink),
            ),
        ];
      },
    );
  }

  Widget _tag(String text, Color fill, Color ink) => Padding(
    padding: const EdgeInsets.only(left: 10),
    child: DecoratedBox(
      decoration: BoxDecoration(color: fill, borderRadius: BorderRadius.circular(6)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        child: Text(text, style: JitanTextStyles.tableCell.copyWith(fontSize: 11, fontWeight: FontWeight.w500, color: ink)),
      ),
    ),
  );
}
