import 'package:flutter/material.dart';
import 'package:jitan_core/jitan_core.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../l10n/admin_text_keys.dart';
import '../schedules/schedule_summary_text.dart';
import 'employee_standing.dart';

/// The employees table (Figma `1682:2`): initials and name, code, group and
/// schedule, on thin lines. Only the exception is marked, after the name:
/// "Not set up" or "Inactive" (greyed); an active employee carries no tag.
/// A row opens the employee (`1531:259`).
///
/// - **Group** lists every group of the employee; none is singled out.
/// - **Schedule** shows the employee's hours ("Mon–Fri 08:00–16:30"):
///   schedules have no names (ERD_GAPS GAP-14).
/// - **Location** is left out: the ERD has no employee location (GAP-11).
class EmployeesTable extends StatelessWidget {
  const EmployeesTable({super.key, required this.employees, required this.onOpen});

  final List<EmployeeSummary> employees;
  final ValueChanged<EmployeeSummary> onOpen;

  /// Column widths proportional to Figma (460/140/240/260).
  static const _flexName = 460;
  static const _flexCode = 140;
  static const _flexGroup = 240;
  static const _flexSchedule = 260;

  @override
  Widget build(BuildContext context) {
    final t = TranslationScope.of(context);
    return JitanSliverTable(
      onRowTap: (i) => onOpen(employees[i]),
      hoverChevron: true,
      divided: true,
      columns: [
        JitanTableColumn(label: t.t(AdminTextKeys.employeeColumnName), flex: _flexName),
        JitanTableColumn(label: t.t(AdminTextKeys.employeeColumnCode), flex: _flexCode),
        JitanTableColumn(label: t.t(AdminTextKeys.employeeColumnType), flex: _flexGroup),
        JitanTableColumn(label: t.t(AdminTextKeys.employeeColumnSchedule), flex: _flexSchedule),
      ],
      rowCount: employees.length,
      cells: (i) => _cells(context, t, employees[i]),
    );
  }

  List<Widget> _cells(BuildContext context, Translations t, EmployeeSummary employee) {
    final unavailable = t.t(CommonTextKeys.valueUnavailable);
    final standing = EmployeeStanding.ofSummary(employee);
    final faded = standing == EmployeeStanding.inactive;
    final ink = faded ? JitanColors.disabledText : JitanColors.ink;
    final quiet = faded ? JitanColors.disabledText : JitanColors.inkMuted;
    final names = [employee.firstName, employee.lastName].whereType<String>().where((part) => part.trim().isNotEmpty);
    return [
      Row(
        children: [
          JitanInitials.person(names, fallback: employee.code, faded: faded),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              _displayName(employee) ?? unavailable,
              style: JitanTextStyles.tableCellStrong.copyWith(color: ink),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (standing != EmployeeStanding.active) ...[
            const SizedBox(width: 10),
            DecoratedBox(
              decoration: BoxDecoration(
                color: standing == EmployeeStanding.notSetUp ? JitanColors.warningSurface : JitanColors.inputFill,
                borderRadius: BorderRadius.circular(6),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                child: Text(
                  standing.label(context),
                  maxLines: 1,
                  style: JitanTextStyles.tableCell.copyWith(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: standing.color,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
      Text(
        employee.code,
        style: JitanTextStyles.tableCell.copyWith(fontSize: 13, color: quiet),
        overflow: TextOverflow.ellipsis,
      ),
      Text(
        employee.groups.isEmpty ? unavailable : employee.groups.join(', '),
        style: JitanTextStyles.tableCell.copyWith(color: ink),
        overflow: TextOverflow.ellipsis,
      ),
      Text(
        switch (employee.schedule) {
          final schedule? when schedule.workDays.isNotEmpty => workHoursDaysSummary(t, schedule),
          _ => unavailable,
        },
        style: JitanTextStyles.tableCell.copyWith(color: quiet),
        overflow: TextOverflow.ellipsis,
      ),
    ];
  }

  /// "First Last" from whichever parts exist; `null` when neither does.
  static String? _displayName(EmployeeSummary employee) {
    final parts = [
      employee.firstName,
      employee.lastName,
    ].whereType<String>().map((part) => part.trim()).where((part) => part.isNotEmpty);
    return parts.isEmpty ? null : parts.join(' ');
  }
}
