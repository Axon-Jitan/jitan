import 'package:flutter/material.dart';
import 'package:jitan_core/jitan_core.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../l10n/admin_text_keys.dart';
import '../schedules/schedule_kind.dart';
import '../schedules/schedule_summary_text.dart';

/// The group's one schedule, when its employees agree on one.
ScheduleVariant? configuredVariant(GroupSchedule? schedule) =>
    schedule?.status == GroupScheduleStatus.configured && schedule!.variants.length == 1 ? schedule.variants.single : null;

/// "Work hours" in a group's panel (Figma `HR / Groups V5 — a group in the
/// panel, Work hours` `1741:52`): the one place a group's days, hours, break,
/// tolerance and rounding are seen and changed. The grouped card, and under
/// it Remove hours and Remove break, quiet and red, with Edit at the right;
/// or one sentence and Set work hours while the group has none.
class GroupHoursTab extends StatelessWidget {
  const GroupHoursTab({
    super.key,
    required this.schedule,
    required this.hasMembers,
    required this.onEdit,
    required this.onRemove,
  });

  final GroupSchedule? schedule;
  final bool hasMembers;

  /// `null` while the group is inactive.
  final VoidCallback? onEdit;

  /// Remove the work hours or the break; `null` while the group is inactive.
  final ValueChanged<ScheduleKind>? onRemove;

  @override
  Widget build(BuildContext context) {
    final t = TranslationScope.of(context);
    final variant = configuredVariant(schedule);
    final differ = schedule?.status == GroupScheduleStatus.employeesDiffer;
    final edit = onEdit;
    final removals = _removals(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 16,
      children: [
        if (variant != null) ...[
          _card(context, t, variant),
          if (removals.isNotEmpty || edit != null)
            Row(
              children: [
                Expanded(child: Wrap(spacing: 14, children: removals)),
                if (edit != null) _link(context.t(AdminTextKeys.groupDetailEdit), JitanColors.vermilion, edit),
              ],
            ),
        ] else ...[
          Text(
            context.t(switch (schedule?.status) {
              GroupScheduleStatus.employeesDiffer => AdminTextKeys.groupDetailHoursDifferText,
              GroupScheduleStatus.noSingleGroupEmployees when hasMembers => AdminTextKeys.groupDetailHoursNoSingleText,
              _ => AdminTextKeys.groupDetailHoursEmptyText,
            }),
            style: JitanTextStyles.stateMessage.copyWith(fontSize: 14),
          ),
          if (edit != null)
            Align(
              alignment: Alignment.centerLeft,
              child: JitanPrimaryButton(
                label: context.t(differ ? AdminTextKeys.groupPageEditHours : AdminTextKeys.groupPageSetHours),
                onPressed: edit,
              ),
            ),
          if (removals.isNotEmpty) Wrap(spacing: 14, children: removals),
        ],
      ],
    );
  }

  Widget _link(String label, Color color, VoidCallback onPressed) => TextButton(
    onPressed: onPressed,
    style: TextButton.styleFrom(
      foregroundColor: color,
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
      minimumSize: Size.zero,
    ),
    child: Text(label, style: JitanTextStyles.tableCellStrong.copyWith(fontSize: 13, color: color)),
  );

  /// Remove hours and Remove break, for what the group has.
  List<Widget> _removals(BuildContext context) {
    final remove = onRemove;
    final group = schedule;
    if (remove == null || group == null) return const [];
    return [
      for (final kind in ScheduleKind.values)
        if (hasSchedule(group, kind))
          _link(
            context.t(kind == ScheduleKind.workHours ? AdminTextKeys.scheduleRemoveHours : AdminTextKeys.scheduleRemoveBreak),
            JitanColors.errorStrong,
            () => remove(kind),
          ),
    ];
  }

  Widget _card(BuildContext context, Translations t, ScheduleVariant variant) {
    final first = variant.workDays.where((d) => d.start != null && d.finish != null).firstOrNull;
    final lengths = {for (final b in variant.breaks) b.lengthMinutes};
    return JitanSettingsCard(
      rows: [
        JitanSettingsRow(label: context.t(AdminTextKeys.scheduleRowWorkDays), value: JitanSettingsRow.text(workDaysText(t, variant))),
        JitanSettingsRow(label: context.t(AdminTextKeys.scheduleRowHours), value: JitanSettingsRow.text(workHoursText(t, variant))),
        JitanSettingsRow(
          label: context.t(AdminTextKeys.scheduleRowBreak),
          value: JitanSettingsRow.text(switch (lengths.length) {
            0 => context.t(AdminTextKeys.groupDetailNoBreak),
            1 => context.t(AdminTextKeys.scheduleBreakMinutes, args: {'minutes': lengths.single}),
            _ => breaksSummary(t, variant),
          }),
        ),
        if (first != null) ...[
          JitanSettingsRow(
            label: context.t(AdminTextKeys.scheduleRowTolerance),
            value: JitanSettingsRow.text(
              context.t(
                AdminTextKeys.groupDetailToleranceValue,
                args: {'arrival': first.start!.toleranceMinutes, 'leaving': first.finish!.toleranceMinutes},
              ),
            ),
          ),
          JitanSettingsRow(
            label: context.t(AdminTextKeys.scheduleRowRounding),
            value: JitanSettingsRow.text(roundingCompactText(t, first.start!.rounding, first.finish!.rounding)),
          ),
        ],
      ],
    );
  }
}
