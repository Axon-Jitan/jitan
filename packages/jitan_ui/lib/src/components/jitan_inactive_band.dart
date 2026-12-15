import 'package:flutter/material.dart';

import '../theme/jitan_colors.dart';
import '../theme/jitan_text_styles.dart';

/// What is out of the ordinary about a record, in a calm band at the top of
/// its panel: that it is inactive, with the one way back beside it (Figma an
/// inactive location `1694:318`, an inactive terminal `1701:264`), or said
/// alone (a group with different hours `1704:227`).
class JitanInactiveBand extends StatelessWidget {
  const JitanInactiveBand({super.key, required this.title, required this.note, this.actionLabel, this.onAction});

  final String title;
  final String note;

  /// The button's words; no button when `null`.
  final String? actionLabel;

  /// `null` while it can't be pressed.
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    decoration: BoxDecoration(color: JitanColors.tableHeader, borderRadius: BorderRadius.circular(12)),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 2,
            children: [
              Text(title, style: JitanTextStyles.tableCellStrong),
              Text(note, style: JitanTextStyles.tableCell.copyWith(fontSize: 12, color: JitanColors.inkMuted)),
            ],
          ),
        ),
        if (actionLabel case final label?) ...[
          const SizedBox(width: 12),
          OutlinedButton(
            onPressed: onAction,
            style: OutlinedButton.styleFrom(
              foregroundColor: JitanColors.ink,
              backgroundColor: JitanColors.surface,
              side: const BorderSide(color: JitanColors.inputBorder),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              minimumSize: const Size(0, 36),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text(label, style: JitanTextStyles.tableCell.copyWith(fontSize: 13, fontWeight: FontWeight.w600)),
          ),
        ],
      ],
    ),
  );
}
