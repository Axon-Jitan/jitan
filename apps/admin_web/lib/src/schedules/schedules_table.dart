import 'package:flutter/material.dart';
import 'package:jitan_core/jitan_core.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../l10n/admin_text_keys.dart';
import 'schedule_rows.dart';
import 'schedule_summary_text.dart';

/// The Schedules table (Figma `HR / Schedules V4` `1704:2`), on thin lines as
/// Companies: group, days and hours, and break. Only the exception is marked:
/// a group whose employees have different hours is tagged after its name. A
/// click on a row opens its pop-up. A phone keeps the group and its days and
/// hours.
class SchedulesTable extends StatelessWidget {
  const SchedulesTable({super.key, required this.rows, required this.onOpen});

  final List<ScheduleRow> rows;
  final ValueChanged<ScheduleRow> onOpen;

  /// As Figma (460 / 360 / 300).
  static const _flex = [460, 360, 300];
  static const _flexPhone = [150, 190];

  @override
  Widget build(BuildContext context) {
    final t = TranslationScope.of(context);
    final phone = MediaQuery.sizeOf(context).width < JitanDimensions.phoneBreakpoint;
    final keys = [
      AdminTextKeys.scheduleColumnName,
      AdminTextKeys.scheduleColumnDaysHours,
      if (!phone) AdminTextKeys.scheduleColumnBreak,
    ];
    return JitanSliverTable(
      minWidth: phone ? 0 : 760,
      onRowTap: (i) => onOpen(rows[i]),
      hoverChevron: true,
      divided: true,
      columns: [
        for (final (i, key) in keys.indexed) JitanTableColumn(label: t.t(key), flex: (phone ? _flexPhone : _flex)[i]),
      ],
      rowCount: rows.length,
      cells: (i) => _cells(t, rows[i], phone: phone),
    );
  }

  List<Widget> _cells(Translations t, ScheduleRow row, {required bool phone}) {
    final variant = row.variant;
    final none = t.t(CommonTextKeys.valueUnavailable);
    final daysAndHours = switch (variant) {
      null => none,
      _ when !row.hasWorkHours => none,
      final v => workHoursDaysSummary(t, v),
    };
    final lengths = {for (final b in variant?.breaks ?? const <BreakSchedule>[]) b.lengthMinutes};
    final breaks = switch (variant) {
      null => none,
      _ when lengths.isEmpty => none,
      _ when lengths.length == 1 => t.t(AdminTextKeys.scheduleBreakMinutes, args: {'minutes': lengths.single}),
      final v => breaksSummary(t, v),
    };
    Widget cell(String text, {bool strong = false}) => Text(
      text,
      overflow: TextOverflow.ellipsis,
      style: strong ? JitanTextStyles.tableCellStrong : JitanTextStyles.tableCell,
    );
    final differs = row.status == ScheduleRowStatus.employeesDiffer;
    return [
      Row(
        children: [
          Flexible(child: cell(row.group.name, strong: true)),
          if (differs) ...[
            const SizedBox(width: 10),
            DecoratedBox(
              decoration: BoxDecoration(color: JitanColors.warningSurface, borderRadius: BorderRadius.circular(6)),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                child: Text(
                  t.t(AdminTextKeys.scheduleStatusDiffer),
                  style: JitanTextStyles.tableCell.copyWith(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: JitanColors.warning,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
      cell(daysAndHours),
      if (!phone) cell(breaks),
    ];
  }
}
