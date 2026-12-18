import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:jitan_ui/jitan_ui.dart';

import 'dashboard_card.dart';
import 'dashboard_tap_row.dart';
import 'dashboard_text.dart';

/// One part of the ring and its legend row; [onOpen] opens the page that
/// shows who was counted.
typedef RingPart = ({String label, int value, double strength, VoidCallback onOpen});

/// Today's status (Figma V11 `1799:2`): everyone scheduled today as one
/// ring in shades of ink, the total in its centre, and every part beside it
/// as a large number under its name (under the ring where there is no room).
/// A click on a part opens the people it counts.
class DashboardRing extends StatelessWidget {
  const DashboardRing({super.key, required this.parts, required this.caption, this.stacked = false});

  final List<RingPart> parts;

  /// Under the total in the centre ("scheduled").
  final String caption;

  /// The legend under the ring rather than beside it. Chosen by the parent,
  /// so the ring has no layout callback and can sit in an [IntrinsicHeight].
  final bool stacked;

  /// Narrower than this, the legend goes under the ring.
  static const stackedBelow = 340.0;

  static const _size = 192.0;

  static final _number = JitanTextStyles.pageTitle.copyWith(
    fontSize: 30,
    height: 1.15,
    letterSpacing: -0.6,
    fontFeatures: const [FontFeature.tabularFigures()],
  );

  @override
  Widget build(BuildContext context) {
    final total = parts.fold(0, (sum, p) => sum + p.value);
    final ring = Semantics(
      label: '$total $caption',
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
                    DashboardText.number(total),
                    style: JitanTextStyles.pageTitle.copyWith(fontSize: 34, height: 1, letterSpacing: -1),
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
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final part in parts)
          DashboardTapRow(
            onTap: part.onOpen,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            DecoratedBox(
                              decoration: BoxDecoration(
                                color: JitanColors.ink.withValues(alpha: math.max(part.strength, 0.14)),
                                shape: BoxShape.circle,
                              ),
                              child: const SizedBox.square(dimension: 8),
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(part.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: DashboardCard.noteStyle),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(DashboardText.number(part.value), style: _number),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right, size: 18, color: JitanColors.disabledText),
                ],
              ),
            ),
          ),
      ],
    );
    return stacked
        ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [Center(child: ring), const SizedBox(height: 16), legend])
        : Row(
            children: [
              ring,
              const SizedBox(width: 40),
              Expanded(child: legend),
            ],
          );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter(this.parts);

  /// Each part's value and how dark it is (1 = ink).
  final List<(int, double)> parts;

  static const _stroke = 16.0;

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
