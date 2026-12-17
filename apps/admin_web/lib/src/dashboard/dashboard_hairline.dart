import 'package:flutter/widgets.dart';
import 'package:jitan_ui/jitan_ui.dart';

/// The thin rule between rows of the Dashboard's period cards (Figma V10.5).
class DashboardHairline extends StatelessWidget {
  const DashboardHairline({super.key});

  static final colour = JitanColors.ink.withValues(alpha: 0.07);

  @override
  Widget build(BuildContext context) => SizedBox(height: 1, child: ColoredBox(color: colour));
}

/// A 3 px share bar on a faint track: [share] of its width, 0 to 1.
class DashboardShareBar extends StatelessWidget {
  const DashboardShareBar({super.key, required this.share});

  final double share;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(2),
    child: SizedBox(
      height: 3,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ColoredBox(color: JitanColors.ink.withValues(alpha: 0.06)),
          FractionallySizedBox(
            alignment: Alignment.centerLeft,
            widthFactor: share.clamp(0.0, 1.0),
            child: ColoredBox(color: JitanColors.ink.withValues(alpha: 0.8)),
          ),
        ],
      ),
    ),
  );
}
