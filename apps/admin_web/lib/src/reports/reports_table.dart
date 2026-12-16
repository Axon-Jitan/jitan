import 'package:flutter/material.dart';
import 'package:jitan_core/jitan_core.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../l10n/admin_text_keys.dart';
import 'report_text.dart';

/// One row per employee (Figma `HR / Reports V6` `1727:2`, phone
/// `1723:890`): a row opens their period, with a › while hovered. A cell with
/// nothing to say stays empty. Travel shows as kilometres, never as hours
/// (product owner, 2026-12-16): "214 km", "96 km + 2 trips" when some trips
/// have no distance, "Unknown" when none has; the column is left out when
/// nobody in the list travelled (`1727:604`). Someone
/// who never registered anything is grey, with "No registrations yet". On a
/// phone only the name, the worked hours and a dot for days to review.
class ReportsTable extends StatelessWidget {
  const ReportsTable({super.key, required this.employees, required this.onOpen});

  final List<HoursReportEmployee> employees;
  final ValueChanged<HoursReportEmployee> onOpen;

  /// Column widths proportional to Figma.
  static const _flexEmployee = 270;
  static const _flexHours = 130;
  static const _flexKilometres = 240;
  static const _flexReview = 180;
  static const _flexPhoneEmployee = 150;
  static const _flexPhoneHours = 150;
  static const _flexPhoneOpen = 44;

  static final _muted = JitanTextStyles.tableCell.copyWith(color: JitanColors.inkMuted);

  @override
  Widget build(BuildContext context) {
    final t = TranslationScope.of(context);
    if (MediaQuery.sizeOf(context).width < JitanDimensions.phoneBreakpoint) return _phone(context, t);
    final travelled = employees.any((e) => e.trips > 0);
    return JitanSliverTable(
      divided: true,
      onRowTap: (i) => onOpen(employees[i]),
      hoverChevron: true,
      columns: [
        JitanTableColumn(label: t.t(AdminTextKeys.reportColumnEmployee), flex: _flexEmployee),
        JitanTableColumn(label: t.t(AdminTextKeys.reportPlanned), flex: _flexHours),
        JitanTableColumn(label: t.t(AdminTextKeys.reportRegistered), flex: _flexHours),
        JitanTableColumn(label: t.t(AdminTextKeys.reportDifference), flex: _flexHours),
        if (travelled) JitanTableColumn(label: t.t(AdminTextKeys.reportColumnKilometres), flex: _flexKilometres),
        JitanTableColumn(label: t.t(AdminTextKeys.reportColumnToReview), flex: _flexReview),
      ],
      rowCount: employees.length,
      cells: (i) {
        final e = employees[i];
        if (!e.everRegistered) {
          return [
            _name(e),
            Text(ReportText.hours(context, e.plannedMinutes), style: _muted),
            const SizedBox.shrink(),
            const SizedBox.shrink(),
            if (travelled) const SizedBox.shrink(),
            Text(context.t(AdminTextKeys.reportNoRegistrations), overflow: TextOverflow.ellipsis, style: _muted),
          ];
        }
        return [
          _name(e),
          Text(ReportText.hours(context, e.plannedMinutes), style: JitanTextStyles.tableCell),
          Text(ReportText.hours(context, e.registeredMinutes), style: JitanTextStyles.tableCellStrong),
          Text(ReportText.difference(context, e.differenceMinutes), style: _muted),
          if (travelled) ReportText.distanceCell(context, e.trips, e.distanceMetres, e.tripsWithoutDistance),
          e.daysToReview == 0
              ? const SizedBox.shrink()
              : Row(
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: const BoxDecoration(color: JitanColors.warning, shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        context.tPlural(AdminTextKeys.reportDays, e.daysToReview),
                        overflow: TextOverflow.ellipsis,
                        style: JitanTextStyles.tableCell.copyWith(color: JitanColors.warning),
                      ),
                    ),
                  ],
                ),
        ];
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
