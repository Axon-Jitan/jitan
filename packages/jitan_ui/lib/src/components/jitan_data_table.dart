import 'package:flutter/material.dart';

import 'jitan_side_scroll.dart';
import '../theme/jitan_colors.dart';
import '../theme/jitan_dimensions.dart';
import '../theme/jitan_text_styles.dart';

/// How a [JitanTableColumn]'s heading and cells are aligned.
enum JitanColumnAlign { start, center, end }

/// A column of [JitanDataTable]. [flex] sets its share of the width.
class JitanTableColumn {
  const JitanTableColumn({
    required this.label,
    required this.flex,
    this.align = JitanColumnAlign.start,
    this.endInset = 0,
    this.minWidth,
  });

  final String label;
  final int flex;

  /// The narrowest it stays readable. When every column of a
  /// [JitanSliverTable] has one and they don't all fit, they keep it and all
  /// but the first slide sideways ([JitanSideScrollRow]).
  final double? minWidth;

  /// Names and text: start. Numbers: as the module's design says. Actions:
  /// end (the rightmost column).
  final JitanColumnAlign align;

  /// Room kept free after the heading and every cell of the last column,
  /// e.g. for the "›" of the row under the pointer, so both stay in line.
  final double endInset;
}

/// The one table of the HR and Admin web pages (table design specification,
/// 2026-10-20): a full-width warm-gray header, compact rows with subtle
/// full-width alternating backgrounds, no grid lines, text vertically
/// centred and cut with "…" instead of overlapping the next column.
///
/// The table is as tall as its rows. With [maxHeight], a long table keeps
/// its header and scrolls its rows inside that height. Below [minWidth] it
/// scrolls horizontally instead of squashing its columns.
///
/// With [onRowTap], rows are clickable (hover highlight, keyboard focusable,
/// announced as buttons).
class JitanDataTable extends StatelessWidget {
  const JitanDataTable({
    super.key,
    required this.columns,
    required this.rows,
    this.minWidth = 760,
    this.maxHeight,
    this.onRowTap,
    this.rowColor,
    this.divided = false,
  });

  final List<JitanTableColumn> columns;

  /// A thin line between rows instead of the alternating background.
  final bool divided;

  /// One list of cell widgets per row, in column order.
  final List<List<Widget>> rows;
  final double minWidth;
  final double? maxHeight;

  /// Called with the row index.
  final ValueChanged<int>? onRowTap;

  /// A background for the row at an index that needs attention (e.g.
  /// [JitanColors.errorSurface] for a row with a problem); `null` keeps the
  /// alternating background.
  final Color? Function(int index)? rowColor;

  @override
  Widget build(BuildContext context) {
    assert(rows.every((cells) => cells.length == columns.length), 'Every row needs one cell per column.');

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth < minWidth ? minWidth : constraints.maxWidth;
        final body = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < rows.length; i++)
              jitanTableRowBackground(
                // Rows 2, 4, …: the subtle alternating background, edge to edge; or a line above each row but the first.
                i,
                colour: rowColor?.call(i),
                divided: divided,
                child: onRowTap == null
                    ? JitanTableRow(columns: columns, cells: rows[i])
                    : JitanTappableRow(
                        onTap: () => onRowTap!(i),
                        child: JitanTableRow(columns: columns, cells: rows[i]),
                      ),
              ),
          ],
        );
        final maxHeight = this.maxHeight;
        final table = SizedBox(
          width: width,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              JitanTableHeaderRow(columns: columns),
              if (maxHeight == null)
                body
              else
                ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: maxHeight - JitanDimensions.tableHeaderHeight),
                  child: SingleChildScrollView(child: body),
                ),
            ],
          ),
        );
        return constraints.maxWidth < minWidth
            ? SingleChildScrollView(scrollDirection: Axis.horizontal, child: table)
            : table;
      },
    );
  }
}

/// The background of row [index] around [child]: [colour] when it has one of
/// its own, else the alternating stripe; with [divided] plain, with a line
/// above every row but the first.
Widget jitanTableRowBackground(int index, {required Widget child, Color? colour, bool divided = false}) => divided
    ? DecoratedBox(
        decoration: BoxDecoration(
          color: colour ?? JitanColors.surface,
          border: index > 0 ? const Border(top: BorderSide(color: JitanColors.inputBorder)) : null,
        ),
        child: child,
      )
    : ColoredBox(color: colour ?? (index.isOdd ? JitanColors.tableStripe : JitanColors.surface), child: child);

/// Whether the pointer is over the table row around a cell, for a cell that
/// shows something only then; `null` where rows do not say (a touch screen,
/// the narrow table).
class JitanRowHover extends InheritedWidget {
  const JitanRowHover({super.key, required this.hovered, required super.child});

  final bool hovered;

  static bool? maybeOf(BuildContext context) => context.dependOnInheritedWidgetOfExactType<JitanRowHover>()?.hovered;

  @override
  bool updateShouldNotify(JitanRowHover oldWidget) => hovered != oldWidget.hovered;
}

/// A table row that opens something: hover highlight, keyboard focusable,
/// and with [hoverChevron] a "›" at the end while hovered (Figma `1524:2`,
/// `1531:2`) for tables with no chevron of their own.
class JitanTappableRow extends StatefulWidget {
  const JitanTappableRow({super.key, required this.onTap, required this.child, this.hoverChevron = false});

  final VoidCallback onTap;
  final Widget child;
  final bool hoverChevron;

  @override
  State<JitanTappableRow> createState() => _JitanTappableRowState();
}

class _JitanTappableRowState extends State<JitanTappableRow> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: widget.onTap,
            onHover: widget.hoverChevron ? (hovered) => setState(() => _hovered = hovered) : null,
            hoverColor: JitanColors.tableHover,
            child: !widget.hoverChevron
                ? widget.child
                : Stack(
                    children: [
                      JitanRowHover(hovered: _hovered, child: widget.child),
                      Positioned(
                        right: 14,
                        top: 0,
                        bottom: 0,
                        child: IgnorePointer(
                          child: AnimatedOpacity(
                            opacity: _hovered ? 1 : 0,
                            duration: const Duration(milliseconds: 120),
                            child: const Icon(Icons.chevron_right, size: 18, color: JitanColors.inkMuted),
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      );
}

/// The warm-gray heading row of a [JitanDataTable], on its own so a page
/// can keep it in view while the rows scroll (a pinned sliver header).
class JitanTableHeaderRow extends StatelessWidget {
  const JitanTableHeaderRow({super.key, required this.columns, this.side});

  final List<JitanTableColumn> columns;

  /// As [JitanTableRow.side]; its bar lies over the bottom of the names.
  final JitanSideScrollController? side;

  @override
  Widget build(BuildContext context) {
    final side = this.side;
    final row = JitanTableRow(
      height: JitanDimensions.tableHeaderHeight,
      columns: columns,
      side: side,
      background: JitanColors.tableHeader,
      cells: [
        for (final column in columns)
          Text(column.label, style: JitanTextStyles.tableHeader, overflow: TextOverflow.ellipsis),
      ],
    );
    return ColoredBox(
      color: JitanColors.tableHeader,
      child: side == null
          ? row
          : Stack(
              children: [
                row,
                Positioned(
                  left: JitanDimensions.tableHorizontalPadding,
                  right: JitanDimensions.tableHorizontalPadding,
                  bottom: 3,
                  child: JitanSideScrollBar(controller: side),
                ),
              ],
            ),
    );
  }
}

/// One row of [JitanDataTable] cells laid out by [columns] (without its
/// background; the table, or a page building rows lazily, colours it).
class JitanTableRow extends StatelessWidget {
  const JitanTableRow({
    super.key,
    this.height = JitanDimensions.tableRowHeight,
    required this.columns,
    required this.cells,
    this.side,
    this.background = JitanColors.surface,
  });

  final double height;
  final List<JitanTableColumn> columns;
  final List<Widget> cells;

  /// When every column has a [JitanTableColumn.minWidth]: the columns
  /// after the first slide sideways under it where they don't all fit.
  final JitanSideScrollController? side;

  /// The row's colour, for the fades at the edges of what slides.
  final Color background;

  static Alignment _alignment(JitanColumnAlign align) => switch (align) {
        JitanColumnAlign.start => Alignment.centerLeft,
        JitanColumnAlign.center => Alignment.center,
        JitanColumnAlign.end => Alignment.centerRight,
      };

  @override
  Widget build(BuildContext context) {
    final side = this.side;
    if (side != null && columns.every((c) => c.minWidth != null)) {
      return SizedBox(
        height: height,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: JitanDimensions.tableHorizontalPadding),
          child: JitanSideScrollGestures(
            controller: side,
            child: JitanSideScrollRow(
              controller: side,
              flexes: [for (final c in columns) c.flex],
              minWidths: [for (final c in columns) c.minWidth!],
              alignments: [for (final c in columns) _alignment(c.align)],
              gap: 12,
              background: background,
              cells: [
                for (final cell in cells) DefaultTextStyle.merge(overflow: TextOverflow.ellipsis, maxLines: 1, child: cell),
              ],
            ),
          ),
        ),
      );
    }
    return _flexRow();
  }

  Widget _flexRow() => SizedBox(
        height: height,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: JitanDimensions.tableHorizontalPadding),
          child: Row(
            children: [
              for (var i = 0; i < columns.length; i++)
                Expanded(
                  flex: columns[i].flex,
                  child: Padding(
                    // A little air between columns so text never touches.
                    padding: EdgeInsets.only(right: i == columns.length - 1 ? columns[i].endInset : 12),
                    child: Align(
                      alignment: _alignment(columns[i].align),
                      child: DefaultTextStyle.merge(
                        overflow: TextOverflow.ellipsis,
                        maxLines: 1,
                        child: cells[i],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
}
