import 'package:flutter/material.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../l10n/terminal_text_keys.dart';

/// The fine line along the bottom edge that runs out before the camera is
/// back (Figma `1754:2`, `1824:3`). [onDark]: on a result.
class TimeLeft extends StatelessWidget {
  const TimeLeft({super.key, required this.time, this.onDark = false});

  final Duration time;
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final color = onDark ? JitanColors.surface : JitanColors.ink;
    return Semantics(
      label: context.t(TerminalTextKeys.backSoon),
      child: SizedBox(
        height: 6,
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 1, end: 0),
          duration: time,
          builder: (context, left, _) => LinearProgressIndicator(
            value: left,
            backgroundColor: color.withValues(alpha: onDark ? 0.12 : 0.08),
            color: color.withValues(alpha: onDark ? 0.9 : 0.85),
          ),
        ),
      ),
    );
  }
}
