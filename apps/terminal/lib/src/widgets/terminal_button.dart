import 'package:flutter/material.dart';
import 'package:jitan_ui/jitan_ui.dart';

import 'terminal_styles.dart';

/// [primary]: the one thing to do on a light screen. [soft]: a second choice.
/// [onDark]: on a result screen.
enum TerminalButtonKind { primary, soft, onDark }

/// The tablet's button (Figma `1747:2`): 72 high, for a finger on a wall.
class TerminalButton extends StatelessWidget {
  const TerminalButton({super.key, required this.label, required this.onPressed, this.kind = TerminalButtonKind.soft});

  final String label;
  final VoidCallback? onPressed;
  final TerminalButtonKind kind;

  static const softFill = Color(0xFFEEECE6);

  @override
  Widget build(BuildContext context) {
    final (fill, text) = switch (kind) {
      TerminalButtonKind.primary => (JitanColors.ink, JitanColors.surface),
      TerminalButtonKind.soft => (softFill, JitanColors.ink),
      TerminalButtonKind.onDark => (JitanColors.surface, JitanColors.ink),
    };
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        backgroundColor: fill,
        foregroundColor: text,
        disabledForegroundColor: text.withValues(alpha: 0.5),
        minimumSize: const Size(200, 72),
        padding: const EdgeInsets.symmetric(horizontal: 40),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        textStyle: TerminalStyles.button,
      ),
      child: Text(label),
    );
  }
}
