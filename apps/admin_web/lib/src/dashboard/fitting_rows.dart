import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Rows one under the other, showing only the whole rows that fit the height
/// it is given (product owner, 2026-12-17: the Today card is as tall as the
/// cards beside it and holds as many people as fit). It asks for only
/// [minRows] rows' height, so the cards beside it set the height unless
/// they are shorter. When rows are left out, the space under the last one
/// is shared between the rows, so the list ends where the card ends. Without a
/// height limit (the cards stacked), the first [rowsWhenFree] rows.
class FittingRows extends MultiChildRenderObjectWidget {
  const FittingRows({super.key, required super.children, this.minRows = 3, this.rowsWhenFree = 7});

  final int minRows;
  final int rowsWhenFree;

  @override
  RenderFittingRows createRenderObject(BuildContext context) =>
      RenderFittingRows(minRows: minRows, rowsWhenFree: rowsWhenFree);

  @override
  void updateRenderObject(BuildContext context, RenderFittingRows renderObject) => renderObject
    ..minRows = minRows
    ..rowsWhenFree = rowsWhenFree;
}

class FittingRowsParentData extends ContainerBoxParentData<RenderBox> {}

class RenderFittingRows extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, FittingRowsParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, FittingRowsParentData> {
  RenderFittingRows({required this._minRows, required this._rowsWhenFree});

  int _minRows;
  set minRows(int value) {
    if (value == _minRows) return;
    _minRows = value;
    markNeedsLayout();
  }

  int _rowsWhenFree;
  set rowsWhenFree(int value) {
    if (value == _rowsWhenFree) return;
    _rowsWhenFree = value;
    markNeedsLayout();
  }

  /// How many rows are shown.
  int get shown => _shown;
  int _shown = 0;

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! FittingRowsParentData) child.parentData = FittingRowsParentData();
  }

  double _heightOf(int rows, double width) {
    var total = 0.0, i = 0;
    var child = firstChild;
    while (child != null && i < rows) {
      total += child.getMaxIntrinsicHeight(width);
      child = childAfter(child);
      i++;
    }
    return total;
  }

  @override
  double computeMinIntrinsicHeight(double width) => _heightOf(_minRows, width);

  @override
  double computeMaxIntrinsicHeight(double width) => _heightOf(_minRows, width);

  @override
  double computeMinIntrinsicWidth(double height) {
    var widest = 0.0;
    for (var child = firstChild; child != null; child = childAfter(child)) {
      widest = math.max(widest, child.getMinIntrinsicWidth(double.infinity));
    }
    return widest;
  }

  @override
  double computeMaxIntrinsicWidth(double height) {
    var widest = 0.0;
    for (var child = firstChild; child != null; child = childAfter(child)) {
      widest = math.max(widest, child.getMaxIntrinsicWidth(double.infinity));
    }
    return widest;
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) => _layout(constraints, dry: true);

  @override
  void performLayout() => size = _layout(constraints, dry: false);

  Size _layout(BoxConstraints constraints, {required bool dry}) {
    final width = constraints.hasBoundedWidth ? constraints.maxWidth : constraints.minWidth;
    final rowConstraints = constraints.hasBoundedWidth
        ? BoxConstraints.tightFor(width: width)
        : BoxConstraints(minWidth: width);
    final limit = constraints.hasBoundedHeight ? constraints.maxHeight : double.infinity;
    var used = 0.0, shown = 0, i = 0;
    var full = false;
    for (var child = firstChild; child != null; child = childAfter(child), i++) {
      final rowSize = dry ? child.getDryLayout(rowConstraints) : (child..layout(rowConstraints, parentUsesSize: true)).size;
      if (!dry) (child.parentData! as FittingRowsParentData).offset = Offset(0, used);
      final fits = !full && used + rowSize.height <= limit + 0.5 && (limit.isFinite || i < _rowsWhenFree);
      if (fits) {
        used += rowSize.height;
        shown++;
      } else {
        full = true;
      }
    }
    if (!dry) {
      _shown = shown;
      // More rows than room: what is left (less than a row) is shared
      // between the rows shown, so no gap gathers at the bottom.
      if (full && shown > 0 && limit.isFinite) {
        final extra = (limit - used) / shown;
        var k = 0;
        for (var child = firstChild; child != null && k < shown; child = childAfter(child), k++) {
          final data = child.parentData! as FittingRowsParentData;
          data.offset = data.offset.translate(0, extra * k + extra / 2);
        }
      }
    }
    return constraints.constrain(Size(width, limit.isFinite ? limit : used));
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    var i = 0;
    for (var child = firstChild; child != null && i < _shown; child = childAfter(child), i++) {
      context.paintChild(child, offset + (child.parentData! as FittingRowsParentData).offset);
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    final visible = <RenderBox>[];
    for (var child = firstChild; child != null && visible.length < _shown; child = childAfter(child)) {
      visible.add(child);
    }
    for (final child in visible.reversed) {
      final offset = (child.parentData! as FittingRowsParentData).offset;
      final hit = result.addWithPaintOffset(
        offset: offset,
        position: position,
        hitTest: (result, transformed) => child.hitTest(result, position: transformed),
      );
      if (hit) return true;
    }
    return false;
  }

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    var i = 0;
    for (var child = firstChild; child != null && i < _shown; child = childAfter(child), i++) {
      visitor(child);
    }
  }
}
