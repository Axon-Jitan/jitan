import 'package:flutter/material.dart';

import '../theme/jitan_colors.dart';
import '../theme/jitan_text_styles.dart';

/// What a record holds, read-only, in a side panel: each label with its
/// value at the right end of the line, thin lines between and around them
/// (Figma a terminal `1701:95`, a schedule `1704:99`).
class JitanFactList extends StatelessWidget {
  const JitanFactList({super.key, required this.facts});

  /// Each label and its value, in order.
  final List<(String, String)> facts;

  static const _line = Divider(height: 1, thickness: 1, color: JitanColors.inputBorder);

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _line,
      for (final (label, value) in facts) ...[
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: Row(
            spacing: 16,
            children: [
              Text(label, style: JitanTextStyles.tableCell.copyWith(color: JitanColors.inkMuted)),
              Expanded(
                child: Text(
                  value,
                  textAlign: TextAlign.end,
                  overflow: TextOverflow.ellipsis,
                  style: JitanTextStyles.tableCell,
                ),
              ),
            ],
          ),
        ),
        _line,
      ],
    ],
  );
}
