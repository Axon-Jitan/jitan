import 'package:flutter/material.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../l10n/admin_text_keys.dart';
import 'chosen_period.dart';
import 'period_button.dart';

/// The period between ‹ and › (Figma `1766:2`): one click goes to the period
/// before or after without opening the picker. › is greyed out when the next
/// period would begin after today.
class PeriodStepper extends StatelessWidget {
  const PeriodStepper({
    super.key,
    required this.period,
    required this.today,
    required this.onChanged,
    this.expanded = false,
  });

  final ChosenPeriod period;
  final DateTime today;
  final ValueChanged<ChosenPeriod> onChanged;

  /// Full width, on a phone.
  final bool expanded;

  @override
  Widget build(BuildContext context) {
    final before = period.stepped(forward: false, today: today);
    final after = period.stepped(forward: true, today: today);
    final button = PeriodButton(period: period, today: today, onChanged: onChanged, expanded: expanded);
    return Row(
      mainAxisSize: expanded ? MainAxisSize.max : MainAxisSize.min,
      spacing: 6,
      children: [
        _Step(
          icon: Icons.chevron_left,
          tooltip: context.t(AdminTextKeys.periodPrevious),
          onTap: before == null ? null : () => onChanged(before),
        ),
        if (expanded) Expanded(child: button) else Flexible(child: button),
        _Step(
          icon: Icons.chevron_right,
          tooltip: context.t(AdminTextKeys.periodNext),
          onTap: after == null ? null : () => onChanged(after),
        ),
      ],
    );
  }
}

/// A square ‹ or ›, as high as the period beside it.
class _Step extends StatelessWidget {
  const _Step({required this.icon, required this.tooltip, required this.onTap});

  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(JitanDimensions.inputRadius);
    return Tooltip(
      message: tooltip,
      child: Opacity(
        opacity: onTap == null ? 0.4 : 1,
        child: Material(
          color: JitanColors.surface,
          shape: RoundedRectangleBorder(borderRadius: radius, side: const BorderSide(color: JitanColors.inputBorder)),
          child: InkWell(
            borderRadius: radius,
            onTap: onTap,
            child: SizedBox.square(
              dimension: JitanDimensions.fieldHeight,
              child: Icon(icon, size: 20, color: JitanColors.ink),
            ),
          ),
        ),
      ),
    );
  }
}
