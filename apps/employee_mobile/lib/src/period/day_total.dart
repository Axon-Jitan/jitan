import 'package:flutter/material.dart';
import 'package:jitan_ui/jitan_ui.dart';

/// A day's or a week's total, standing on the page (Figma `1854:2`, `1857:2`): a quiet label, one
/// big value and a short line under it. No box, as on Home.
class DayTotal extends StatelessWidget {
  const DayTotal({super.key, required this.label, required this.value, this.line, this.progress, this.smallValue = false, this.centred = false});

  /// "Registered today", "Registered".
  final String label;

  /// "7h 30m".
  final String value;

  /// "Planned 8h 00m · 30 min break".
  final String? line;

  /// How far the period is (0 to 1), as a thin line between the value and
  /// [line] ("of 176h planned"); none without it.
  final double? progress;

  /// A few words instead of a number ("Not counted yet").
  final bool smallValue;

  /// Under a day's clock: in the middle, as the clock is.
  final bool centred;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: centred ? CrossAxisAlignment.center : CrossAxisAlignment.stretch,
    children: [
      Text(label, style: JitanMobileTextStyles.label),
      SizedBox(height: smallValue ? 6 : 8),
      FittedBox(
        fit: BoxFit.scaleDown,
        alignment: centred ? Alignment.center : Alignment.centerLeft,
        child: Text(value, style: smallValue ? JitanMobileTextStyles.pageTitle : JitanMobileTextStyles.hero),
      ),
      if (progress case final progress?) ...[
        const SizedBox(height: 16),
        ExcludeSemantics(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(2),
            child: LinearProgressIndicator(
              value: progress.clamp(0, 1).toDouble(),
              minHeight: 4,
              backgroundColor: JitanColors.clockTrack,
              valueColor: const AlwaysStoppedAnimation(JitanColors.ink),
            ),
          ),
        ),
        const SizedBox(height: 4),
      ],
      if (line case final line?) ...[const SizedBox(height: 4), Text(line, textAlign: centred ? TextAlign.center : null, style: JitanMobileTextStyles.detail)],
    ],
  );
}
