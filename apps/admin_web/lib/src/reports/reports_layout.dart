import 'package:flutter/material.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../time_records/time_record_card.dart';

// The layout both Reports views share (Figma `1571:2`, `1571:390`).

/// The period and Export, at the top right; on a phone one line under the
/// title, the period taking the room. [customise] sits before Export
/// (Figma `1807:2`); a phone has none, its table keeps its own columns.
Widget reportHeaderActions(Widget period, Widget export, {required bool phone, Widget? customise}) => phone
    ? Row(spacing: 10, children: [Expanded(child: period), export])
    : Row(mainAxisSize: MainAxisSize.min, spacing: 12, children: [Flexible(child: period), ?customise, export]);

/// From this width the header has room for Customise beside the period and
/// Export; narrower, the chosen columns stay and the button waits.
const customiseFrom = 1000.0;

/// "Customise", a quiet button as on the Dashboard (Figma `1799:37`).
Widget customiseButton(String label, VoidCallback onPressed) => TextButton(
  onPressed: onPressed,
  style: TextButton.styleFrom(
    foregroundColor: JitanColors.ink,
    textStyle: JitanTextStyles.tableCell.copyWith(fontWeight: FontWeight.w500),
  ),
  child: Text(label),
);

/// One line (Figma `1710:298`): Employees · Projects at the left, the search
/// ([searchWidth] wide) and any [filters] at the right. Narrower than
/// [reportOneLineFrom], the tabs go above the others; on a phone all stack.
Widget reportToolbar({
  required double width,
  required Widget viewSwitch,
  required Widget search,
  List<Widget> filters = const [],
  double searchWidth = 260,
}) {
  if (width < JitanDimensions.phoneBreakpoint) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [Align(alignment: Alignment.centerLeft, child: viewSwitch), search, ...filters],
    );
  }
  if (width < reportOneLineFrom) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 12,
      children: [
        viewSwitch,
        Row(spacing: 12, children: [Expanded(child: search), ...filters]),
      ],
    );
  }
  return Row(
    spacing: 12,
    children: [
      Expanded(child: Align(alignment: Alignment.centerLeft, child: viewSwitch)),
      SizedBox(width: searchWidth, child: search),
      ...filters,
    ],
  );
}

/// From this width the tabs, the search and the company fit on one line.
const reportOneLineFrom = 760.0;

/// The quiet ⓘ line under a report's table: how many, and what the numbers
/// mean.
Widget reportNote(List<String> parts) => SliverToBoxAdapter(
  child: Padding(padding: const EdgeInsets.fromLTRB(4, 14, 4, 0), child: TimeRecordNote(parts.join(' · '))),
);
