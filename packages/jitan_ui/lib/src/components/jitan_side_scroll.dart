import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/jitan_colors.dart';

/// Where the columns of one table are, sideways: every row and its column
/// names share it, so they slide together (product owner, 2026-12-18).
class JitanSideScrollController extends ChangeNotifier {
  double _offset = 0;
  double _content = 0;
  double _visible = 0;
  bool _notifyScheduled = false;
  bool _hovered = false;
  bool _moving = false;
  Timer? _rest;

  /// How long the bar stays after the columns stop sliding.
  static const barLingers = Duration(seconds: 1);

  /// The bar shows only while the pointer is over the table or the columns
  /// slide, and fades out after (2026-12-21): the edge's fade already says
  /// there is more.
  bool get showsBar => scrolls && (_hovered || _moving);

  void _hover(bool on) {
    if (on == _hovered) return;
    _hovered = on;
    notifyListeners();
  }

  double get offset => _offset;

  /// The width of the columns that slide, and how much of it is in view.
  double get content => _content;
  double get visible => _visible;

  double get maxOffset => math.max(0, _content - _visible);

  /// Whether the columns are wider than their room.
  bool get scrolls => maxOffset > 0.5;

  void scrollBy(double dx) => jumpTo(_offset + dx);

  void jumpTo(double offset) {
    final clamped = offset.clamp(0.0, maxOffset);
    if (clamped == _offset) return;
    _offset = clamped;
    _moving = true;
    _rest?.cancel();
    _rest = Timer(barLingers, () {
      _moving = false;
      notifyListeners();
    });
    notifyListeners();
  }

  @override
  void dispose() {
    _rest?.cancel();
    super.dispose();
  }

  /// A row measured during layout: what slides and its room. Listeners hear
  /// of it after the frame, never while it is being built.
  void _measured(double content, double visible) {
    if (content == _content && visible == _visible) return;
    _content = content;
    _visible = visible;
    _offset = _offset.clamp(0.0, maxOffset);
    if (_notifyScheduled) return;
    _notifyScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _notifyScheduled = false;
      if (hasListeners) notifyListeners();
    });
  }
}

/// One row of a table whose columns may not all fit: where they fit, the
/// cells share the width by [flexes], as any table row; where they don't,
/// each keeps its [minWidths] and the middle ones slide sideways under
/// [controller], the first [pinnedFirst] and last [pinnedLast] staying in
/// place (the name; an action). A soft fade in [background] at each edge
/// that has more beyond it.
class JitanSideScrollRow extends StatelessWidget {
  const JitanSideScrollRow({
    super.key,
    required this.controller,
    required this.cells,
    required this.flexes,
    required this.minWidths,
    this.alignments,
    this.pinnedFirst = 1,
    this.pinnedLast = 0,
    this.gap = 0,
    this.background = JitanColors.surface,
  });

  final JitanSideScrollController controller;
  final List<Widget> cells;
  final List<int> flexes;
  final List<double> minWidths;

  /// Each cell's place in its column; centred left when `null`.
  final List<Alignment>? alignments;
  final int pinnedFirst;
  final int pinnedLast;

  /// Air after each cell but the last, so text never touches.
  final double gap;
  final Color background;

  static const _fade = 28.0;

  Widget _cell(int i) => Padding(
    padding: EdgeInsets.only(right: i == cells.length - 1 ? 0 : gap),
    child: Align(alignment: alignments?[i] ?? Alignment.centerLeft, child: cells[i]),
  );

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final total = minWidths.fold(0.0, (sum, w) => sum + w);
      if (total <= constraints.maxWidth) {
        return Row(
          children: [
            for (var i = 0; i < cells.length; i++) Expanded(flex: flexes[i], child: ClipRect(child: _cell(i))),
          ],
        );
      }
      final last = cells.length - pinnedLast;
      double width(int from, int to) => minWidths.sublist(from, to).fold(0.0, (sum, w) => sum + w);
      final content = width(pinnedFirst, last);
      final visible = math.max(0.0, constraints.maxWidth - width(0, pinnedFirst) - width(last, cells.length));
      controller._measured(content, visible);
      return Row(
        children: [
          for (var i = 0; i < pinnedFirst; i++) SizedBox(width: minWidths[i], child: ClipRect(child: _cell(i))),
          Expanded(
            child: ClipRect(
              child: ListenableBuilder(
                listenable: controller,
                builder: (context, _) => Stack(
                  children: [
                    Positioned.fill(
                      child: Transform.translate(
                        offset: Offset(-controller.offset, 0),
                        child: OverflowBox(
                          alignment: Alignment.centerLeft,
                          minWidth: content,
                          maxWidth: content,
                          child: Row(
                            children: [
                              for (var i = pinnedFirst; i < last; i++)
                                SizedBox(width: minWidths[i], child: ClipRect(child: _cell(i))),
                            ],
                          ),
                        ),
                      ),
                    ),
                    if (controller.offset > 0.5) _edge(left: true),
                    if (controller.offset < controller.maxOffset - 0.5) _edge(left: false),
                  ],
                ),
              ),
            ),
          ),
          for (var i = last; i < cells.length; i++) SizedBox(width: minWidths[i], child: ClipRect(child: _cell(i))),
        ],
      );
    },
  );

  Widget _edge({required bool left}) => Positioned(
    left: left ? 0 : null,
    right: left ? null : 0,
    top: 0,
    bottom: 0,
    width: _fade,
    child: IgnorePointer(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: left ? Alignment.centerLeft : Alignment.centerRight,
            end: left ? Alignment.centerRight : Alignment.centerLeft,
            colors: [background, background.withValues(alpha: 0)],
          ),
        ),
      ),
    ),
  );
}

/// Slides [controller]'s columns from [child]: a trackpad's sideways swipe,
/// the mouse wheel with Shift, or a drag. Up and down stay the page's. The
/// pointer over [child] shows the bar.
class JitanSideScrollGestures extends StatelessWidget {
  const JitanSideScrollGestures({super.key, required this.controller, required this.child});

  final JitanSideScrollController controller;
  final Widget child;

  void _signal(PointerSignalEvent event) {
    if (event is! PointerScrollEvent || !controller.scrolls) return;
    final delta = event.scrollDelta;
    final dx = delta.dx != 0 ? delta.dx : (HardwareKeyboard.instance.isShiftPressed ? delta.dy : 0.0);
    if (dx == 0) return;
    GestureBinding.instance.pointerSignalResolver.register(event, (_) => controller.scrollBy(dx));
  }

  @override
  Widget build(BuildContext context) => MouseRegion(
    onEnter: (_) => controller._hover(true),
    onExit: (_) => controller._hover(false),
    child: Listener(
      onPointerSignal: _signal,
      onPointerPanZoomUpdate: (event) {
        final pan = event.panDelta;
        if (controller.scrolls && pan.dx.abs() > pan.dy.abs()) controller.scrollBy(-pan.dx);
      },
      child: ListenableBuilder(
        listenable: controller,
        builder: (context, child) => GestureDetector(
          behavior: HitTestBehavior.translucent,
          onHorizontalDragUpdate: controller.scrolls ? (details) => controller.scrollBy(-details.delta.dx) : null,
          child: child,
        ),
        child: child,
      ),
    ),
  );
}

/// A thin bar saying how far the columns have slid, to drag them by: no
/// track, a light thumb, there only while the table is under the pointer or
/// sliding ([JitanSideScrollController.showsBar]). Laid over the bottom of
/// the column names.
class JitanSideScrollBar extends StatelessWidget {
  const JitanSideScrollBar({super.key, required this.controller});

  final JitanSideScrollController controller;

  static const thickness = 3.0;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      if (!controller.scrolls) return const SizedBox(height: thickness);
      return LayoutBuilder(
        builder: (context, constraints) {
          final track = constraints.maxWidth;
          final thumb = math.max(40.0, track * controller.visible / controller.content);
          final left = (track - thumb) * controller.offset / controller.maxOffset;
          return AnimatedOpacity(
            opacity: controller.showsBar ? 1 : 0,
            duration: const Duration(milliseconds: 200),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onHorizontalDragUpdate: (d) => controller.scrollBy(d.delta.dx * controller.maxOffset / math.max(1, track - thumb)),
              child: SizedBox(
                height: thickness,
                child: Stack(
                  children: [
                    Positioned(
                      left: left,
                      width: thumb,
                      top: 0,
                      bottom: 0,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: JitanColors.ink.withValues(alpha: 0.22),
                          borderRadius: BorderRadius.circular(thickness),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      );
    },
  );
}
