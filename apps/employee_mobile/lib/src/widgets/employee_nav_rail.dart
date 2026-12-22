import 'package:flutter/material.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../today/today_widgets.dart';
import 'employee_nav_icon.dart';

/// The tab bar of a tablet held sideways, down the left side (Figma
/// `1919:82`, product owner 2026-12-22): the wordmark, then Home, Period, QR
/// and Profile stacked, the chosen one in vermilion. The same tabs as
/// [EmployeeNavBar].
class EmployeeNavRail extends StatelessWidget {
  const EmployeeNavRail({super.key, required this.items});

  final List<EmployeeNavItem> items;

  static const width = 104.0;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: width,
    child: Column(
      children: [
        const SizedBox(height: 32),
        const JitanWordmark(),
        const SizedBox(height: 40),
        for (final item in items) ...[_item(item), const SizedBox(height: 16)],
      ],
    ),
  );

  Widget _item(EmployeeNavItem item) {
    final colour = item.selected ? JitanColors.vermilion : JitanColors.inkMuted;
    return Semantics(
      selected: item.selected,
      button: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: item.onTap,
        child: SizedBox(
          width: 80,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(
              children: [
                EmployeeNavIconView(icon: item.icon, color: colour),
                const SizedBox(height: 4),
                Text(
                  item.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: JitanMobileTextStyles.caption.copyWith(
                    fontSize: 11,
                    height: 1.4,
                    fontWeight: item.selected ? FontWeight.w600 : FontWeight.w400,
                    color: colour,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
