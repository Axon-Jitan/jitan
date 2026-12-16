import 'package:flutter/material.dart';
import 'package:jitan_ui/jitan_ui.dart';

import 'terminal_styles.dart';

/// A field a visitor types in (Figma `1757:29`): its label above, and what is
/// wrong with it underneath.
class TerminalField extends StatelessWidget {
  const TerminalField({
    super.key,
    required this.label,
    required this.controller,
    required this.maxLength,
    this.error,
    this.phone = false,
    this.autofocus = false,
    this.last = false,
    this.onChanged,
    this.onSubmitted,
  });

  final String label;
  final TextEditingController controller;
  final int maxLength;
  final String? error;

  /// A number pad instead of letters.
  final bool phone;
  final bool autofocus;

  /// The keyboard's key says "done" instead of "next".
  final bool last;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onSubmitted;

  static const _line = Color(0xFFE7E5E0);

  static OutlineInputBorder _border(Color color, double width) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(24),
    borderSide: BorderSide(color: color, width: width),
  );

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: TerminalStyles.rowDetail),
      const SizedBox(height: 12),
      TextField(
        controller: controller,
        autofocus: autofocus,
        autocorrect: false,
        enableSuggestions: false,
        keyboardType: phone ? TextInputType.phone : TextInputType.text,
        textCapitalization: phone ? TextCapitalization.none : TextCapitalization.words,
        textInputAction: last ? TextInputAction.done : TextInputAction.next,
        maxLength: maxLength,
        onChanged: onChanged,
        onSubmitted: onSubmitted == null ? null : (_) => onSubmitted!(),
        cursorColor: JitanColors.ink,
        style: TerminalStyles.lead,
        decoration: InputDecoration(
          filled: true,
          fillColor: JitanColors.surface,
          counterText: '',
          contentPadding: const EdgeInsets.symmetric(horizontal: 32, vertical: 22),
          border: _border(_line, 1),
          enabledBorder: _border(error == null ? _line : JitanColors.warning, error == null ? 1 : 2),
          focusedBorder: _border(error == null ? JitanColors.ink : JitanColors.warning, 2),
        ),
      ),
      // Always there, so nothing moves when it appears.
      SizedBox(
        height: 36,
        child: Align(
          alignment: Alignment.centerLeft,
          child: Text(error ?? '', style: TerminalStyles.rowDetail.copyWith(color: JitanColors.warning)),
        ),
      ),
    ],
  );
}
