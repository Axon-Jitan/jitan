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

  /// A card's heading with its quiet link at the right ("See everyone ›",
  /// "See all 3 ›", "Show fewer").
  static Widget header({required String title, String? link, VoidCallback? onLink, bool chevron = true, Widget? trailing}) =>
      Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 16, 8),
        child: Row(
          children: [
            Expanded(
              child: Semantics(
                header: true,
                child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: titleStyle),
              ),
            ),
            ?trailing,
            if (link != null)
              TextButton(
                onPressed: onLink,
                style: TextButton.styleFrom(
                  foregroundColor: JitanColors.inkMuted,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  minimumSize: const Size(0, 32),
                  textStyle: noteStyle,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(link),
                    if (chevron) ...[const SizedBox(width: 4), const Icon(Icons.chevron_right, size: 16)],
                  ],
                ),
              ),
          ],
        ),
      );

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
