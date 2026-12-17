import 'package:flutter/material.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../l10n/admin_text_keys.dart';
import 'visit_text.dart';

/// The Visitors table (Figma `1762:2`), on thin lines as Terminals: a row
/// opens the visit. In "All visits" someone still inside says "Here now"
/// where the others say when they left, and the arrival carries its day when
/// the period has several ([withDay], `1762:282`). "Inside now" has no Left
/// column (`1762:506`). A phone keeps the visitor and the last column.
class VisitorsTable extends StatelessWidget {
  const VisitorsTable({super.key, required this.visits, required this.onOpen, this.inside = false, this.withDay = false});

  final List<Visit> visits;
  final ValueChanged<Visit> onOpen;

  /// "Inside now": no Left column.
  final bool inside;
  final bool withDay;

  // As Figma (380 / 280 / 180 / 260).
  static const _flexVisitor = 380;
  static const _flexVisiting = 280;
  static const _flexArrived = 180;
  static const _flexLeft = 260;
  static const _flexPhoneVisitor = 200;
  static const _flexPhoneLeft = 120;

  Widget _visitor(Visit visit) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(visit.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: JitanTextStyles.tableCellStrong),
      if (visit.company case final company?)
        Text(
          company,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: JitanTextStyles.tableCell.copyWith(fontSize: 12, color: JitanColors.inkMuted),
        ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final t = TranslationScope.of(context);
    final phone = MediaQuery.sizeOf(context).width < JitanDimensions.phoneBreakpoint;
    Widget arrived(Visit visit) =>
        Text(VisitText.arrived(context, visit, withDay: withDay), overflow: TextOverflow.ellipsis, style: JitanTextStyles.tableCell);
    final arrivedColumn = JitanTableColumn(label: t.t(AdminTextKeys.visitorsColumnArrived), flex: _flexArrived);
    return JitanSliverTable(
      minWidth: phone ? 0 : 760,
      onRowTap: (i) => onOpen(visits[i]),
      hoverChevron: true,
      divided: true,
      columns: [
        JitanTableColumn(label: t.t(AdminTextKeys.visitorsColumnVisitor), flex: phone ? _flexPhoneVisitor : _flexVisitor),
        if (!phone) JitanTableColumn(label: t.t(AdminTextKeys.visitorsColumnVisiting), flex: _flexVisiting),
        if (inside)
          phone ? JitanTableColumn(label: t.t(AdminTextKeys.visitorsColumnArrived), flex: _flexPhoneLeft) : arrivedColumn
        else ...[
          if (!phone) arrivedColumn,
          JitanTableColumn(label: t.t(AdminTextKeys.visitorsColumnLeft), flex: phone ? _flexPhoneLeft : _flexLeft),
        ],
        // "Inside now" keeps the space Left would take, so its columns stand
        // where they stand in "All visits".
        if (inside && !phone) const JitanTableColumn(label: '', flex: _flexLeft),
      ],
      rowCount: visits.length,
      cells: (i) {
        final visit = visits[i];
        return [
          _visitor(visit),
          if (!phone) Text(visit.host, overflow: TextOverflow.ellipsis, style: JitanTextStyles.tableCell),
          if (inside)
            arrived(visit)
          else ...[
            if (!phone) arrived(visit),
            Text(
              visit.departureLocal ?? t.t(AdminTextKeys.visitorsHereNow),
              overflow: TextOverflow.ellipsis,
              style: visit.isHere ? JitanTextStyles.tableCellStrong : JitanTextStyles.tableCell,
            ),
          ],
          if (inside && !phone) const SizedBox.shrink(),
        ];
      },
    );
  }
}
