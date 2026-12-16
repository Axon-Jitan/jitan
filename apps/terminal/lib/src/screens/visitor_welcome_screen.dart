import 'package:flutter/material.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../l10n/terminal_text_keys.dart';
import '../widgets/terminal_button.dart';
import '../widgets/terminal_styles.dart';

/// Figma `1757:15`: a visitor says whether they are arriving or leaving.
class VisitorWelcomeScreen extends StatelessWidget {
  const VisitorWelcomeScreen({super.key, required this.onArriving, required this.onLeaving, required this.onBack});

  final VoidCallback onArriving;
  final VoidCallback onLeaving;
  final VoidCallback onBack;

  Widget _card(String title, String detail, VoidCallback onTap) => Expanded(
    child: Material(
      color: JitanColors.surface,
      borderRadius: BorderRadius.circular(28),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        // Grows with its words: another language may need more lines.
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 220),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 32),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 10,
              children: [
                Text(title, style: TerminalStyles.resultProject),
                Text(detail, style: TerminalStyles.hint),
              ],
            ),
          ),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(56, 28, 56, 40),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(context.t(TerminalTextKeys.visitorWelcome), style: TerminalStyles.heading),
        const SizedBox(height: 8),
        Text(context.t(TerminalTextKeys.visitorWelcomeHint), style: TerminalStyles.hint.copyWith(fontSize: 26)),
        const SizedBox(height: 52),
        Expanded(
          child: SingleChildScrollView(
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 24,
                children: [
                  _card(context.t(TerminalTextKeys.visitorArriving), context.t(TerminalTextKeys.visitorArrivingHint), onArriving),
                  _card(context.t(TerminalTextKeys.visitorLeaving), context.t(TerminalTextKeys.visitorLeavingHint), onLeaving),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        TerminalButton(label: context.t(TerminalTextKeys.back), onPressed: onBack),
      ],
    ),
  );
}
