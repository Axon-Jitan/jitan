import 'package:flutter/material.dart';
import 'package:jitan_ui/jitan_ui.dart';

import 'dashboard_card.dart';

/// One person in a Dashboard list (Figma V10.2 `1782:2`): initials, the
/// name with a note under it, a quiet value at the right and a chevron.
/// [alert] marks someone who needs HR now: vermilion initials and value.
class DashboardPersonRow extends StatelessWidget {
  const DashboardPersonRow({
    super.key,
    required this.firstName,
    required this.lastName,
    required this.code,
    required this.note,
    this.value,
    this.alert = false,
    this.onOpen,
    this.padding = EdgeInsets.zero,
  });

  final String? firstName;
  final String? lastName;
  final String code;
  final String note;
  final String? value;
  final bool alert;
  final VoidCallback? onOpen;
  final EdgeInsetsGeometry padding;

  /// Beside the name on someone's birthday.
  static const cake = '\u{1F382}';

  /// "Mia Holm", or the code without a name.
  static String nameOf(String? firstName, String? lastName, String code) {
    final names = [firstName, lastName].whereType<String>().where((n) => n.trim().isNotEmpty).toList();
    return names.isEmpty ? code : names.join(' ');
  }

  String get _initials {
    final names = [firstName, lastName].whereType<String>().where((n) => n.trim().isNotEmpty).toList();
    return names.isEmpty
        ? code.characters.take(2).toString().toUpperCase()
        : names.take(2).map((p) => p.trim().characters.first).join().toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final colour = alert ? JitanColors.vermilion : JitanColors.ink;
    return InkWell(
      hoverColor: JitanColors.tableHover,
      onTap: onOpen,
      child: Padding(
        padding: padding.add(const EdgeInsets.symmetric(vertical: 7)),
        child: Row(
          children: [
            ExcludeSemantics(
              child: DecoratedBox(
                decoration: BoxDecoration(color: colour.withValues(alpha: alert ? 0.1 : 0.06), shape: BoxShape.circle),
                child: SizedBox.square(
                  dimension: 32,
                  child: Center(
                    child: Text(_initials, style: JitanTextStyles.tableCellStrong.copyWith(fontSize: 12, color: colour)),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    nameOf(firstName, lastName, code),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: JitanTextStyles.tableCell.copyWith(fontWeight: FontWeight.w500),
                  ),
                  const SizedBox(height: 2),
                  Text(note, maxLines: 1, overflow: TextOverflow.ellipsis, style: DashboardCard.noteStyle),
                ],
              ),
            ),
            if (value case final value?) ...[
              const SizedBox(width: 12),
              Text(
                value,
                style: DashboardCard.noteStyle.copyWith(fontWeight: FontWeight.w500, color: alert ? JitanColors.vermilion : null),
              ),
            ],
            const SizedBox(width: 8),
            const Icon(Icons.chevron_right, size: 18, color: JitanColors.disabledText),
          ],
        ),
      ),
    );
  }
}
