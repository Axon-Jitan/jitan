import 'package:flutter/material.dart';

import '../theme/jitan_colors.dart';
import '../theme/jitan_dimensions.dart';
import 'jitan_data_table.dart';
import 'jitan_side_scroll.dart';
import 'jitan_surface_card.dart';

/// [JitanDataTable] for a scrolling list page ([JitanListPage]): a sliver
/// whose heading row stays in view while its rows pass (pinned, with a soft
/// shadow), rows built only as they come into view, and an optional
/// [footer] (e.g. "Showing 4 of 124") closing the card. Narrower than
/// [minWidth] it is one card that scrolls sideways instead.
///
/// When every column has a [JitanTableColumn.minWidth] and they don't all
/// fit, the first column stays and the others slide sideways together, rows
/// and heading alike, with a thin bar under the column names.
class JitanSliverTable extends StatefulWidget {
  const JitanSliverTable({
    super.key,
    required this.columns,
    required this.rowCount,
    required this.cells,
    this.footer,
    this.minWidth = 760,
    this.rowColor,
    this.onRowTap,
    this.hoverChevron = false,
    this.divided = false,
  });

  /// As [JitanDataTable.divided].
  final bool divided;

  final List<JitanTableColumn> columns;
  final int rowCount;

  /// The cells of row [index], in column order.
  final List<Widget> Function(int index) cells;
  final Widget? footer;
  final double minWidth;

  /// As [JitanDataTable.rowColor].
  final Color? Function(int index)? rowColor;

  /// As [JitanDataTable.onRowTap]: rows open something (e.g. a group's
  /// page), with a hover highlight.
  final ValueChanged<int>? onRowTap;

  /// With [onRowTap]: a "›" at the end of the hovered row.
  final bool hoverChevron;

  static const _radius = Radius.circular(JitanDimensions.tableCardRadius);

  @override
  State<JitanSliverTable> createState() => _JitanSliverTableState();
}

class _JitanSliverTableState extends State<JitanSliverTable> {
  final _side = JitanSideScrollController();

  @override
  void dispose() {
    _side.dispose();
    super.dispose();
  }

  List<JitanTableColumn> get columns => widget.columns;
  int get rowCount => widget.rowCount;
  List<Widget> Function(int index) get cells => widget.cells;
  double get minWidth => widget.minWidth;
  Color? Function(int index)? get rowColor => widget.rowColor;
  ValueChanged<int>? get onRowTap => widget.onRowTap;
  bool get divided => widget.divided;
  static const _radius = JitanSliverTable._radius;

  /// The side scroll when every column says how narrow it may get.
  JitanSideScrollController? get _sideOrNull => columns.every((c) => c.minWidth != null) ? _side : null;

  Color _background(int i) =>
      rowColor?.call(i) ?? (divided || i.isEven ? JitanColors.surface : JitanColors.tableStripe);

  @override
  Widget build(BuildContext context) => SliverLayoutBuilder(
    builder: (context, constraints) {
      final footer = widget.footer;
      final side = _sideOrNull;
      if (constraints.crossAxisExtent < minWidth) {
        return SliverToBoxAdapter(
          child: JitanSurfaceCard(
            radius: JitanDimensions.tableCardRadius,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                JitanDataTable(
                  columns: columns,
                  minWidth: minWidth,
                  rows: [for (var i = 0; i < rowCount; i++) cells(i)],
                  rowColor: rowColor,
                  onRowTap: onRowTap,
                  divided: divided,
                ),
                ?footer,
              ],
            ),
          ),
        );
      }
      return SliverMainAxisGroup(
        slivers: [
          SliverPersistentHeader(pinned: true, delegate: _PinnedHeading(columns, side)),
          SliverList.builder(
            itemCount: rowCount,
            itemBuilder: (context, i) {
              final row = jitanTableRowBackground(
                i,
                colour: rowColor?.call(i),
                divided: divided,
                child: onRowTap == null
                    ? JitanTableRow(columns: columns, cells: cells(i), side: side, background: _background(i))
                    : JitanTappableRow(
                        onTap: () => onRowTap!(i),
                        hoverChevron: widget.hoverChevron,
                        child: JitanTableRow(columns: columns, cells: cells(i), side: side, background: _background(i)),
                      ),
              );
              // Without a footer the last row closes the card.
              return footer == null && i == rowCount - 1
                  ? ClipRRect(
                      borderRadius: const BorderRadius.only(bottomLeft: _radius, bottomRight: _radius),
                      child: row,
                    )
                  : row;
            },
          ),
          if (footer != null)
            SliverToBoxAdapter(
              child: DecoratedBox(
                decoration: const BoxDecoration(
                  color: JitanColors.surface,
                  borderRadius: BorderRadius.only(bottomLeft: _radius, bottomRight: _radius),
                ),
                child: footer,
              ),
            ),
        ],
      );
    },
  );
}

/// The heading row as a pinned sliver header, drawn as the top of the card.
class _PinnedHeading extends SliverPersistentHeaderDelegate {
  const _PinnedHeading(this.columns, this.side);

  final List<JitanTableColumn> columns;
  final JitanSideScrollController? side;

  static const _top = BorderRadius.only(topLeft: JitanSliverTable._radius, topRight: JitanSliverTable._radius);

  @override
  double get minExtent => JitanDimensions.tableHeaderHeight;

  @override
  double get maxExtent => JitanDimensions.tableHeaderHeight;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) => DecoratedBox(
    // A soft shadow while rows pass beneath it.
    decoration: BoxDecoration(
      borderRadius: _top,
      boxShadow: [
        if (overlapsContent || shrinkOffset > 0)
          BoxShadow(color: JitanColors.ink.withValues(alpha: 0.08), blurRadius: 10, offset: const Offset(0, 3)),
      ],
    ),
    child: ClipRRect(borderRadius: _top, child: JitanTableHeaderRow(columns: columns, side: side)),
  );

  @override
  bool shouldRebuild(_PinnedHeading old) =>
      old.side != side ||
      old.columns.map((c) => c.minWidth).join('|') != columns.map((c) => c.minWidth).join('|') ||
      old.columns.map((c) => c.label).join('|') != columns.map((c) => c.label).join('|');
}

/// A loading, empty or error state in the table card, as a sliver.
class JitanTableStateSliver extends StatelessWidget {
  const JitanTableStateSliver({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => SliverToBoxAdapter(
    child: JitanSurfaceCard(
      radius: JitanDimensions.tableCardRadius,
      child: SizedBox(height: JitanDimensions.tableStateHeight, child: child),
    ),
  );
}
