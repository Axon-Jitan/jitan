import 'package:flutter/material.dart';
import 'package:jitan_core/jitan_core.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../l10n/admin_text_keys.dart';
import 'report_column.dart';
import 'report_text.dart';

/// One row per employee (Figma `HR / Reports V6` `1727:2`, phone
/// `1723:890`): a row opens their period, with a › while hovered. A cell with
/// nothing to say stays empty. Travel shows as kilometres, never as hours
/// (product owner, 2026-12-16): "214 km", "Unknown" when no trip has a
/// distance; the column is left out when
/// nobody in the list travelled (`1727:604`). Someone
/// who never registered anything is grey, with "No registrations yet". On a
/// phone only the name, the worked hours and a dot for days to review.
///
/// Figma `HR / Reports V7` (`1807:1713`; product owner, 2026-12-18): HR
/// chooses the [columns] in Customise; Employee is always there, and a
/// phone keeps its own three.
class ReportsTable extends StatelessWidget {
  const ReportsTable({
    super.key,
    required this.employees,
    required this.onOpen,
    this.columns = const [ReportColumn.planned, ReportColumn.worked, ReportColumn.difference, ReportColumn.kilometres, ReportColumn.toReview],
    this.companies = const {},
  });

  final List<HoursReportEmployee> employees;
  final ValueChanged<HoursReportEmployee> onOpen;

  /// The columns after Employee, in the table's order.
  final List<ReportColumn> columns;

  /// The names of the companies the page knows, for the Company column.
  final Map<int, String> companies;

  /// Column widths proportional to Figma.
  static const _flexEmployee = 270;
  static const _flexPhoneEmployee = 150;

  /// Employee stays in place while the other columns slide, at this width.
  static const _minEmployee = 220.0;
  static const _flexPhoneHours = 150;
  static const _flexPhoneOpen = 44;

  static final _muted = JitanTextStyles.tableCell.copyWith(color: JitanColors.inkMuted);

  @override
  Widget build(BuildContext context) {
    final t = TranslationScope.of(context);
    if (MediaQuery.sizeOf(context).width < JitanDimensions.phoneBreakpoint) return _phone(context, t);
    final travelled = employees.any((e) => e.trips > 0);
    final shown = [
      for (final column in columns)
        if (column != ReportColumn.kilometres || travelled) column,
    ];
    return JitanSliverTable(
      divided: true,
      onRowTap: (i) => onOpen(employees[i]),
      hoverChevron: true,
      columns: [
        JitanTableColumn(label: t.t(AdminTextKeys.reportColumnEmployee), flex: _flexEmployee, minWidth: _minEmployee),
        for (final column in shown) JitanTableColumn(label: column.title(context), flex: column.flex, minWidth: column.minWidth),
      ],
      rowCount: employees.length,
      cells: (i) {
        final e = employees[i];
        return [_name(e), for (final column in shown) column.cell(context, e, companies)];
      },
    );
  }

  Widget _name(HoursReportEmployee e) => Text.rich(
    TextSpan(
      children: [
        TextSpan(
          text: ReportText.name(e),
          style: e.everRegistered ? JitanTextStyles.tableCellStrong : JitanTextStyles.tableCellStrong.copyWith(color: JitanColors.inkMuted),
        ),
        TextSpan(text: '  ${e.code}', style: JitanTextStyles.stateMessage.copyWith(fontSize: 12)),
      ],
    ),
    overflow: TextOverflow.ellipsis,
  );

  Widget _phone(BuildContext context, Translations t) => JitanSliverTable(
    divided: true,
    minWidth: 0,
    onRowTap: (i) => onOpen(employees[i]),
    columns: [
      JitanTableColumn(label: t.t(AdminTextKeys.reportColumnEmployee), flex: _flexPhoneEmployee),
      JitanTableColumn(label: t.t(AdminTextKeys.reportRegistered), flex: _flexPhoneHours, align: JitanColumnAlign.end),
      const JitanTableColumn(label: '', flex: _flexPhoneOpen, align: JitanColumnAlign.end),
    ],
    rowCount: employees.length,
    cells: (i) {
      final e = employees[i];
      return [
        _name(e),
        e.everRegistered
            ? Text(ReportText.hours(context, e.registeredMinutes), style: JitanTextStyles.tableCell)
            : Text(context.t(AdminTextKeys.reportNoRegistrations), maxLines: 1, overflow: TextOverflow.ellipsis, style: _muted.copyWith(fontSize: 12)),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            if (e.daysToReview > 0)
              Container(
                width: 6,
                height: 6,
                decoration: const BoxDecoration(color: JitanColors.warning, shape: BoxShape.circle),
              ),
            const Icon(Icons.chevron_right, size: 18, color: JitanColors.inkMuted),
          ],
        ),
      ];
    },
  );
}
