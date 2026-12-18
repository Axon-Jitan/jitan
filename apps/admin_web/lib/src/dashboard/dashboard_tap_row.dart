import 'package:flutter/material.dart';
import 'package:jitan_ui/jitan_ui.dart';

/// A Dashboard row that opens something (product owner, 2026-12-18). Its
/// hover highlight reaches [bleed] past the row on both sides, so words never
/// touch its edge, and has the same rounded corners on every card. The row
/// itself keeps its place: its words line up with the card's other words.
class DashboardTapRow extends StatelessWidget {
  const DashboardTapRow({super.key, required this.onTap, required this.child});

  final VoidCallback? onTap;
  final Widget child;

  /// How far the highlight reaches past the row on each side.
  static const bleed = 12.0;

  /// Every highlight's corners.
  static const radius = 8.0;

  @override
  Widget build(BuildContext context) => Stack(
    clipBehavior: Clip.none,
    children: [
      child,
      // The ink paints on the card, under the words.
      Positioned(
        left: -bleed,
        right: -bleed,
        top: 0,
        bottom: 0,
        child: InkWell(
          onTap: onTap,
          hoverColor: JitanColors.tableHover,
          borderRadius: BorderRadius.circular(radius),
        ),
      ),
    ],
  );
}
