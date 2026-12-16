import 'package:flutter/material.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../l10n/terminal_text_keys.dart';
import '../widgets/terminal_styles.dart';

/// [result]: it went through; the whole screen is dark while it shows.
/// [attention]: someone has to do something; the screen stays light.
enum MessageTone { result, attention }

/// One thing to say, in the middle of the tablet (Figma `1747:17`,
/// `1749:60`): checked in or out, the same scan again, tablet ready, ask HR,
/// no connection.
class MessageScreen extends StatelessWidget {
  const MessageScreen({
    super.key,
    required this.tone,
    required this.title,
    required this.text,
    this.below = const [],
    this.returnsIn,
  });

  final MessageTone tone;
  final String title;
  final String text;
  final List<Widget> below;

  /// How long until the camera is back: shown as a bar that runs out.
  final Duration? returnsIn;

  @override
  Widget build(BuildContext context) {
    final result = tone == MessageTone.result;
    final ink = result ? JitanColors.surface : JitanColors.ink;
    return Stack(
      children: [
        Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(56, 0, 56, 72),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 136,
                  height: 136,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: result ? JitanColors.surface.withValues(alpha: 0.16) : JitanColors.warningSurface,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    result ? Icons.check : Icons.priority_high,
                    size: 64,
                    color: result ? JitanColors.surface : JitanColors.warning,
                  ),
                ),
                const SizedBox(height: 40),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    title,
                    textAlign: TextAlign.center,
                    style: (result ? TerminalStyles.display : TerminalStyles.title).copyWith(color: ink),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  text,
                  textAlign: TextAlign.center,
                  style: result
                      ? TerminalStyles.lead.copyWith(color: JitanColors.surface.withValues(alpha: 0.85))
                      : TerminalStyles.body,
                ),
                ...below,
              ],
            ),
          ),
        ),
        if (returnsIn case final time?)
          Positioned(left: 0, right: 0, bottom: 56, child: Center(child: _TimeLeft(time: time))),
      ],
    );
  }
}

/// The thin bar that runs out before the camera comes back.
class _TimeLeft extends StatelessWidget {
  const _TimeLeft({required this.time});

  final Duration time;

  @override
  Widget build(BuildContext context) => Semantics(
    label: context.t(TerminalTextKeys.backSoon),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(3),
      child: SizedBox(
        width: 280,
        height: 6,
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 1, end: 0),
          duration: time,
          builder: (context, left, _) => LinearProgressIndicator(
            value: left,
            backgroundColor: JitanColors.surface.withValues(alpha: 0.28),
            color: JitanColors.surface,
          ),
        ),
      ),
    ),
  );
}
