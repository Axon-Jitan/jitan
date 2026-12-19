import 'package:flutter/material.dart';
import 'package:jitan_ui/jitan_ui.dart';

/// A day's or a week's total, standing on the page (Figma `1854:2`, `1857:2`): a quiet label, one
/// big value and a short line under it. No box, as on Home.
class DayTotal extends StatelessWidget {
  const DayTotal({super.key, required this.label, required this.value, this.line, this.smallValue = false, this.centred = false});

  /// "Registered today", "Registered".
  final String label;

  /// "7h 30m".
  final String value;

  /// "Planned 8h 00m · 30 min break".
  final String? line;

  /// A few words instead of a number ("Not counted yet").
  final bool smallValue;

  /// Under a clock with nothing else on the page: in the middle, as the
  /// clock is.
  final bool centred;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: centred ? CrossAxisAlignment.center : CrossAxisAlignment.start,
    children: [
      Text(label, style: JitanMobileTextStyles.label),
      SizedBox(height: smallValue ? 6 : 8),
      FittedBox(
        fit: BoxFit.scaleDown,
        alignment: centred ? Alignment.center : Alignment.centerLeft,
        child: Text(value, style: smallValue ? JitanMobileTextStyles.pageTitle : JitanMobileTextStyles.hero),
      ),
      if (line case final line?) ...[const SizedBox(height: 4), Text(line, textAlign: centred ? TextAlign.center : null, style: JitanMobileTextStyles.detail)],
    ],
  );
}
