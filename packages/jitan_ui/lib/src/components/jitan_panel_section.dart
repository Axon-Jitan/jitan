import 'package:flutter/material.dart';

import '../theme/jitan_colors.dart';
import '../theme/jitan_text_styles.dart';

/// One part of a side panel's form, under a small heading ("Hours",
/// "Rules"): the forms that were wizards show every part on one page
/// (Figma "… one page — side panel", 2026-12-11).
class JitanPanelSection extends StatelessWidget {
  const JitanPanelSection({super.key, required this.title, required this.children, this.first = false, this.divided = false});

  final String title;
  final List<Widget> children;

  /// The page's first section: no space above it.
  final bool first;

  /// A thin line above the section, with the same room on both sides of it.
  final bool divided;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(top: first ? 0 : (divided ? 24 : 28)),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (divided) ...[
          const Divider(height: 1, thickness: 1, color: JitanColors.inputBorder),
          const SizedBox(height: 24),
        ],
        Semantics(
          header: true,
          child: Text(title, style: JitanTextStyles.tableCellStrong.copyWith(fontSize: 15, color: JitanColors.ink)),
        ),
        const SizedBox(height: 12),
        ...children,
      ],
    ),
  );
}
