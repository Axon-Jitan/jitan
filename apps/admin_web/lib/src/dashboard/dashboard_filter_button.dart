import 'package:flutter/material.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../l10n/admin_text_keys.dart';
import 'dashboard_tap_row.dart';

/// A small filter on a Dashboard card (Figma V11): "Group  All ⌄", in the
/// look of the period's picker. Choosing "All" clears it.
class DashboardFilterButton<T> extends StatelessWidget {
  const DashboardFilterButton({
    super.key,
    required this.label,
    required this.options,
    required this.value,
    required this.onChanged,
  });

  final String label;

  /// Each choice and its name, in order.
  final List<(T, String)> options;
  final T? value;
  final ValueChanged<T?> onChanged;

  static const height = 34.0;

  @override
  Widget build(BuildContext context) {
    final all = context.t(AdminTextKeys.dashboardFilterAll);
    final chosen = options.where((o) => o.$1 == value).map((o) => o.$2).firstOrNull ?? all;
    final radius = BorderRadius.circular(DashboardTapRow.radius);
    return Semantics(
      button: true,
      label: '$label: $chosen',
      excludeSemantics: true,
      child: PopupMenuButton<int>(
        tooltip: '',
        position: PopupMenuPosition.under,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        color: JitanColors.surface,
        onSelected: (i) => onChanged(i < 0 ? null : options[i].$1),
        itemBuilder: (context) => [
          PopupMenuItem(value: -1, child: Text(all, style: JitanTextStyles.tableCell)),
          for (final (i, (_, name)) in options.indexed)
            PopupMenuItem(value: i, child: Text(name, style: JitanTextStyles.tableCell)),
        ],
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: value == null ? JitanColors.surface : JitanColors.ink.withValues(alpha: 0.05),
            borderRadius: radius,
            border: Border.all(color: JitanColors.inputBorder),
          ),
          child: SizedBox(
            height: height,
            child: Padding(
              padding: const EdgeInsets.only(left: 12, right: 8),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(label, style: JitanTextStyles.tableCell.copyWith(fontSize: 13, fontWeight: FontWeight.w500)),
                  const SizedBox(width: 6),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 140),
                    child: Text(
                      chosen,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: JitanTextStyles.tableCell.copyWith(fontSize: 13, color: JitanColors.inkMuted),
                    ),
                  ),
                  const SizedBox(width: 4),
                  const Icon(Icons.keyboard_arrow_down, size: 16, color: JitanColors.inkMuted),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
