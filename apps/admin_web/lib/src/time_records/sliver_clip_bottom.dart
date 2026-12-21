import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Paints its sliver only down to where it ends. A day's pinned date draws
/// its column names below its own height; without this, a day that is
/// scrolling away laid them over the next day's date (2026-12-21).
class SliverClipBottom extends SingleChildRenderObjectWidget {
  const SliverClipBottom({super.key, required Widget sliver}) : super(child: sliver);

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderSliverClipBottom();
}

class _RenderSliverClipBottom extends RenderProxySliver {
  /// Room on the sides and above, so a shadow there is never cut.
  static const _slack = 1e4;

  final _clip = LayerHandle<ClipRectLayer>();

  @override
  void paint(PaintingContext context, Offset offset) {
    final child = this.child;
    if (child == null || !geometry!.visible) {
      _clip.layer = null;
      return;
    }
    _clip.layer = context.pushClipRect(
      needsCompositing,
      offset,
      Rect.fromLTRB(-_slack, -_slack, constraints.crossAxisExtent + _slack, geometry!.paintExtent),
      (context, offset) => context.paintChild(child, offset),
      oldLayer: _clip.layer,
    );
  }

  @override
  void dispose() {
    _clip.layer = null;
    super.dispose();
  }
}
