import 'package:flutter/material.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../l10n/admin_text_keys.dart';
import 'visit_text.dart';

/// The Visitors table (Figma `1758:2`), on thin lines as Terminals: a row
/// opens the visit. Someone still inside says "Here now" where the others
/// say when they left. A phone keeps the visitor and that.
class VisitorsTable extends StatelessWidget {
  const VisitorsTable({super.key, required this.visits, required this.onOpen});

  final List<Visit> visits;
  final ValueChanged<Visit> onOpen;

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
    return JitanSliverTable(
      minWidth: phone ? 0 : 760,
      onRowTap: (i) => onOpen(visits[i]),
      hoverChevron: true,
      divided: true,
      columns: [
        JitanTableColumn(label: t.t(AdminTextKeys.visitorsColumnVisitor), flex: phone ? _flexPhoneVisitor : _flexVisitor),
        if (!phone) ...[
          JitanTableColumn(label: t.t(AdminTextKeys.visitorsColumnVisiting), flex: _flexVisiting),
          JitanTableColumn(label: t.t(AdminTextKeys.visitorsColumnArrived), flex: _flexArrived),
        ],
        JitanTableColumn(label: t.t(AdminTextKeys.visitorsColumnLeft), flex: phone ? _flexPhoneLeft : _flexLeft),
      ],
      rowCount: visits.length,
      cells: (i) {
        final visit = visits[i];
        return [
          _visitor(visit),
          if (!phone) ...[
            Text(visit.host, overflow: TextOverflow.ellipsis, style: JitanTextStyles.tableCell),
            Text(VisitText.arrived(context, visit), overflow: TextOverflow.ellipsis, style: JitanTextStyles.tableCell),
          ],
          Text(
            visit.departureLocal ?? t.t(AdminTextKeys.visitorsHereNow),
            overflow: TextOverflow.ellipsis,
            style: visit.isHere ? JitanTextStyles.tableCellStrong : JitanTextStyles.tableCell,
          ),
        ];
      },
    );
  }
}
