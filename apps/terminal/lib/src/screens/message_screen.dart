import 'package:flutter/material.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../widgets/terminal_styles.dart';

/// Someone has to do something (Figma `1749:60`): ask HR, no connection. The
/// screen stays light, with the amber mark and what to do under it.
class MessageScreen extends StatelessWidget {
  const MessageScreen({super.key, required this.title, required this.text, this.below = const []});

  final String title;
  final String text;
  final List<Widget> below;

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(56, 0, 56, 72),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 136,
            height: 136,
            alignment: Alignment.center,
            decoration: const BoxDecoration(color: JitanColors.warningSurface, shape: BoxShape.circle),
            child: const Icon(Icons.priority_high, size: 64, color: JitanColors.warning),
          ),
          const SizedBox(height: 40),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(title, textAlign: TextAlign.center, style: TerminalStyles.title),
          ),
          const SizedBox(height: 12),
          Text(text, textAlign: TextAlign.center, style: TerminalStyles.body),
          ...below,
        ],
      ),
    ),
  );
}
