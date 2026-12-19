import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../l10n/employee_text_keys.dart';

/// The big "08 : 04" of a time entered by hand (Figma `1858:2`): hours and
/// minutes typed separately, two digits each, standing on the page with a
/// thin line under them.
class TimeDigits extends StatelessWidget {
  const TimeDigits({super.key, required this.hours, required this.minutes, this.error = false});

  final TextEditingController hours;
  final TextEditingController minutes;

  /// A red line: the time can't be used (still to come).
  final bool error;

  /// Two digits of the same width each, so nothing moves while typing.
  static const _digitsWidth = 64.0;

  @override
  Widget build(BuildContext context) {
    final style = JitanMobileTextStyles.hero.copyWith(fontSize: 48, height: 58 / 48, fontFeatures: const [FontFeature.tabularFigures()]);
    Widget part(TextEditingController controller, String label) => SizedBox(
      width: _digitsWidth,
      child: TextField(
        controller: controller,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(2)],
        style: style,
        cursorColor: JitanColors.ink,
        decoration: InputDecoration(
          border: InputBorder.none,
          isCollapsed: true,
          semanticCounterText: label,
          hintText: '00',
          hintStyle: style.copyWith(color: JitanColors.inputBorder),
        ),
        onTap: () => controller.selection = TextSelection(baseOffset: 0, extentOffset: controller.text.length),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Semantics(label: context.t(EmployeeTextKeys.entryHour), child: part(hours, context.t(EmployeeTextKeys.entryHour))),
            Padding(
              padding: const EdgeInsets.only(left: 10, right: 14),
              child: Text(':', style: style.copyWith(fontSize: 36, height: 44 / 36, fontWeight: FontWeight.w500, color: JitanColors.inkMuted)),
            ),
            Semantics(label: context.t(EmployeeTextKeys.entryMinute), child: part(minutes, context.t(EmployeeTextKeys.entryMinute))),
          ],
        ),
        // The line keeps its room when it turns red and thicker.
        SizedBox(
          height: 11,
          child: Align(
            alignment: Alignment.bottomCenter,
            child: Container(height: error ? 1.5 : 1, color: error ? JitanColors.errorStrong : JitanColors.inputBorder),
          ),
        ),
      ],
    );
  }
}
