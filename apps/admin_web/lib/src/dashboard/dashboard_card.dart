import 'package:flutter/material.dart';
import 'package:jitan_ui/jitan_ui.dart';

/// A Dashboard card (Figma `1646:2`): a white surface lifted a little off
/// the page by a soft shadow.
class DashboardCard extends StatelessWidget {
  const DashboardCard({super.key, required this.child, this.padding = EdgeInsets.zero});

  final Widget child;
  final EdgeInsetsGeometry padding;

  static const radius = 20.0;

  static final titleStyle = JitanTextStyles.stateTitle.copyWith(letterSpacing: -0.2);

  /// A small capital label ("RIGHT NOW").
  static final labelStyle = JitanTextStyles.tableCell.copyWith(
    fontSize: 11,
    fontWeight: FontWeight.w500,
    letterSpacing: 1.4,
    color: JitanColors.inkMuted,
  );

  static final noteStyle = JitanTextStyles.tableCell.copyWith(fontSize: 13, color: JitanColors.inkMuted);

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: JitanColors.surface,
      borderRadius: BorderRadius.circular(radius),
      boxShadow: [
        BoxShadow(color: JitanColors.ink.withValues(alpha: 0.05), offset: const Offset(0, 10), blurRadius: 30),
        BoxShadow(color: JitanColors.ink.withValues(alpha: 0.04), offset: const Offset(0, 1), blurRadius: 2),
      ],
    ),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: Material(
        type: MaterialType.transparency,
        child: Padding(padding: padding, child: child),
      ),
    ),
  );
}
