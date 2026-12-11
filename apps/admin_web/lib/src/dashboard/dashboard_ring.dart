import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:jitan_ui/jitan_ui.dart';

import 'dashboard_card.dart';
import 'dashboard_text.dart';

/// One part of the ring and its legend row; [onOpen] opens the page that
/// shows who was counted.
typedef RingPart = ({String label, int value, double strength, VoidCallback onOpen});

/// Today's status (Figma `1646:2`): everyone scheduled today as one ring in
/// shades of ink, the first part's number in its centre, and every part
/// listed beside it (under it where there is no room). A click on a part
/// opens the people it counts.
class DashboardRing extends StatelessWidget {
  const DashboardRing({super.key, required this.parts, required this.caption, required this.heading});

  final List<RingPart> parts;

  /// Under the number in the centre ("working").
  final String caption;

  /// Above the legend ("of 94 scheduled today").
  final String heading;

  static const _size = 148.0;
  static const _stackedBelow = 340.0;

  @override
  Widget build(BuildContext context) {
    final ring = Semantics(
      label: '${parts.first.value} $caption',
      child: SizedBox.square(
        dimension: _size,
        child: CustomPaint(
          painter: _RingPainter([for (final p in parts) (p.value, p.strength)]),
          child: ExcludeSemantics(
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    DashboardText.number(parts.first.value),
                    style: JitanTextStyles.pageTitle.copyWith(fontSize: 44, height: 1, letterSpacing: -1.5),
                  ),
                  const SizedBox(height: 4),
                  Text(caption, style: DashboardCard.noteStyle.copyWith(fontSize: 12)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    final legend = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 6, bottom: 6),
          child: Text(heading, style: DashboardCard.noteStyle.copyWith(fontSize: 14)),
        ),
        for (final part in parts)
          InkWell(
            borderRadius: BorderRadius.circular(8),
            hoverColor: JitanColors.tableHover,
            onTap: part.onOpen,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: JitanColors.ink.withValues(alpha: math.max(part.strength, 0.14)),
                      shape: BoxShape.circle,
                    ),
                    child: const SizedBox.square(dimension: 8),
                  ),
                  const SizedBox(width: 10),
                  ConstrainedBox(
                    constraints: const BoxConstraints(minWidth: 24),
                    child: Text(
                      DashboardText.number(part.value),
                      style: JitanTextStyles.tableCellStrong.copyWith(fontSize: 15),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Flexible(
                    child: Text(
                      part.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: DashboardCard.noteStyle.copyWith(fontSize: 14),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
    return LayoutBuilder(
      builder: (context, constraints) => constraints.maxWidth < _stackedBelow
          ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [ring, const SizedBox(height: 20), legend])
          : Row(
              children: [
                ring,
                const SizedBox(width: 26),
                Flexible(child: legend),
              ],
            ),
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter(this.parts);

  /// Each part's value and how dark it is (1 = ink).
  final List<(int, double)> parts;

  static const _stroke = 15.0;

  /// The gap between two parts, in radians.
  static const _gap = 0.05;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(_stroke / 2);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = _stroke;
    final total = parts.fold(0, (sum, p) => sum + p.$1);
    if (total == 0) {
      canvas.drawArc(rect, 0, math.pi * 2, false, paint..color = JitanColors.ink.withValues(alpha: 0.08));
      return;
    }
    final shown = parts.where((p) => p.$1 > 0).length;
    var start = -math.pi / 2;
    for (final (value, strength) in parts) {
      if (value == 0) continue;
      final sweep = value / total * math.pi * 2;
      final gap = shown > 1 ? _gap : 0.0;
      canvas.drawArc(
        rect,
        start + gap / 2,
        math.max(sweep - gap, 0.01),
        false,
        paint..color = JitanColors.ink.withValues(alpha: strength),
      );
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) => !_same(old.parts, parts);

  static bool _same(List<(int, double)> a, List<(int, double)> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}
