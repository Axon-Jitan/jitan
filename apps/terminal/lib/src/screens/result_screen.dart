import 'package:flutter/material.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../l10n/terminal_text_keys.dart';
import '../widgets/terminal_styles.dart';

/// It went through (Figma `1754:2`, `1754:29`): the screen is dark, one thing
/// is very large and set to the left, and what else there is to know stays
/// quiet around it. A fine line along the bottom edge runs out before the
/// camera is back.
class ResultScreen extends StatelessWidget {
  const ResultScreen({
    super.key,
    required this.title,
    this.returnsIn,
    this.label,
    this.time,
    this.timeLabel,
    this.detail,
    this.below,
  });

  /// The one large thing: a greeting, or the project they are now on.
  final String title;

  /// The quiet line above it: "Checked in".
  final String? label;

  /// `HH:mm`. Beside [label], or as large as [title] when [timeLabel] says
  /// what it is ("from"): then the moment matters as much as the name.
  final String? time;
  final String? timeLabel;

  /// Under the title: where the project is.
  final String? detail;

  /// Under a hairline: the project they are on, with Change.
  final Widget? below;

  /// How long before the camera is back; `null` once a touch stopped it.
  final Duration? returnsIn;

  static final _quiet = JitanColors.surface.withValues(alpha: 0.65);

  /// Where the tick and its line start under the header (Figma `1754:29`,
  /// `1754:2`, `1757:109`).
  static const _greetingTop = 150.0;
  static const _largeTop = 300.0;

  @override
  Widget build(BuildContext context) {
    final largeTime = timeLabel != null && time != null;
    final quiet = TerminalStyles.resultLabel.copyWith(color: _quiet);
    final hero = (largeTime ? TerminalStyles.hero : TerminalStyles.greeting).copyWith(color: JitanColors.surface);
    return Stack(
      children: [
        Padding(
          // As drawn: a greeting starts high, whatever follows it; a project
          // and its time, on their own, start lower.
          padding: EdgeInsets.fromLTRB(56, largeTime ? _largeTop : _greetingTop, 56, 56),
          child: Align(
            alignment: Alignment.topLeft,
            child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: JitanColors.surface.withValues(alpha: 0.16), shape: BoxShape.circle),
                    child: const Icon(Icons.check, size: 28, color: JitanColors.surface),
                  ),
                  const SizedBox(width: 16),
                  if (label case final label?) Expanded(child: Text(label, style: quiet)) else const Spacer(),
                  if (timeLabel ?? (largeTime ? null : time) case final right?) Text(right, style: quiet),
                ],
              ),
              SizedBox(height: largeTime ? 40 : 32),
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(title, maxLines: 1, style: hero),
                    ),
                  ),
                  if (largeTime) ...[
                    const SizedBox(width: 48),
                    Text(
                      time!,
                      style: TerminalStyles.hero.copyWith(
                        fontWeight: FontWeight.w400,
                        color: JitanColors.surface.withValues(alpha: 0.42),
                      ),
                    ),
                  ],
                ],
              ),
              if (detail case final detail?) ...[
                SizedBox(height: largeTime ? 26 : 16),
                Text(detail, style: TerminalStyles.lead.copyWith(color: JitanColors.surface.withValues(alpha: 0.72))),
              ],
              if (below case final below?) ...[
                const SizedBox(height: 104),
                Divider(height: 1, thickness: 1, color: JitanColors.surface.withValues(alpha: 0.16)),
                const SizedBox(height: 40),
                below,
              ],
            ],
          ),
          ),
        ),
        if (returnsIn case final time?) Positioned(left: 0, right: 0, bottom: 0, child: _TimeLeft(time: time)),
      ],
    );
  }
}

/// The fine line along the bottom edge that runs out before the camera is
/// back.
class _TimeLeft extends StatelessWidget {
  const _TimeLeft({required this.time});

  final Duration time;

  @override
  Widget build(BuildContext context) => Semantics(
    label: context.t(TerminalTextKeys.backSoon),
    child: SizedBox(
      height: 6,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 1, end: 0),
        duration: time,
        builder: (context, left, _) => LinearProgressIndicator(
          value: left,
          backgroundColor: JitanColors.surface.withValues(alpha: 0.12),
          color: JitanColors.surface.withValues(alpha: 0.9),
        ),
      ),
    ),
  );
}
