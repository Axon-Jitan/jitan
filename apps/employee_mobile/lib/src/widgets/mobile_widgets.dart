import 'package:flutter/material.dart';
import 'package:jitan_ui/jitan_ui.dart';

/// A setup picture that fills the room it is given (Figma `1881:20`,
/// `1882:2`, 2026-12-21): radius 24, the image covering it. The pictures are
/// drawn tall (2 : 3) for this room, so little is cropped. Measured, it asks
/// for [minHeight], so a small phone scrolls instead.
class FillingIllustration extends StatelessWidget {
  const FillingIllustration({super.key, required this.asset});

  /// `assets/illustrations/<name>.png` in this app.
  final String asset;

  static const minHeight = 210.0;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: RoomFill(
        minHeight: minHeight,
        child: Image.asset(asset, fit: BoxFit.cover, filterQuality: FilterQuality.medium),
      ),
    ),
  );
}

/// Takes all the room a [PhoneStepPage] with `fillsRoom` gives it. Measured,
/// it answers [minHeight] whatever its child is (an image would answer its
/// full size, a camera nothing), so on a small phone the page scrolls.
class RoomFill extends StatelessWidget {
  const RoomFill({super.key, required this.minHeight, required this.child});

  final double minHeight;
  final Widget child;

  @override
  Widget build(BuildContext context) => CustomSingleChildLayout(delegate: _FillLayout(minHeight), child: child);
}

class _FillLayout extends SingleChildLayoutDelegate {
  const _FillLayout(this.minHeight);

  final double minHeight;

  @override
  Size getSize(BoxConstraints constraints) =>
      Size(constraints.maxWidth, constraints.hasBoundedHeight ? constraints.maxHeight : minHeight);

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) => BoxConstraints.tight(getSize(constraints));

  @override
  bool shouldRelayout(_FillLayout old) => old.minHeight != minHeight;
}

/// A password field (Figma "Field / Password"): white, 50 px, radius 14,
/// with a show/hide toggle. A red outline and message mark [error].
class PasswordField extends StatefulWidget {
  const PasswordField({
    super.key,
    required this.controller,
    required this.label,
    required this.hint,
    required this.showLabel,
    required this.hideLabel,
    this.error,
    this.textInputAction,
    this.onSubmitted,
    this.onChanged,
    this.autofillHints,
    this.phone = false,
    this.lined = false,
  }) : assert(!lined || phone, 'Only the phone look stands on a line');

  final TextEditingController controller;
  final String label;
  final String hint;
  final String showLabel;
  final String hideLabel;
  final String? error;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onSubmitted;
  final ValueChanged<String>? onChanged;
  final Iterable<String>? autofillHints;

  /// The calm phone look (Figma `1591:170`): 13 px label, 52 px field,
  /// 15 px text. Onboarding uses it; sign-in follows when it is redrawn.
  final bool phone;

  /// The password on a thin line instead of in a white box (Figma `1877:2`,
  /// 2026-12-19): the line turns dark where you type and red where
  /// something is wrong. Change password uses it.
  final bool lined;

  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  bool _obscured = true;

  @override
  Widget build(BuildContext context) {
    final hasError = widget.error != null;
    OutlineInputBorder border(Color color, double width) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: color, width: width),
    );
    final phone = widget.phone;
    final lined = widget.lined;
    UnderlineInputBorder line(Color color, double width) =>
        UnderlineInputBorder(borderSide: BorderSide(color: color, width: width));
    final errorColor = phone ? JitanColors.error : JitanColors.errorStrong;
    final textStyle = phone ? JitanMobileTextStyles.rowText : JitanMobileTextStyles.fieldText;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(widget.label, style: phone ? JitanMobileTextStyles.label : JitanMobileTextStyles.fieldLabel),
        SizedBox(height: lined ? 0 : (phone ? 8 : 6)),
        SizedBox(
          height: lined ? 45 : (phone ? 52 : 50),
          child: TextField(
            controller: widget.controller,
            obscureText: _obscured,
            enableSuggestions: false,
            autocorrect: false,
            keyboardType: TextInputType.visiblePassword,
            textInputAction: widget.textInputAction,
            onSubmitted: widget.onSubmitted,
            onChanged: widget.onChanged,
            autofillHints: widget.autofillHints,
            style: textStyle,
            decoration: InputDecoration(
              hintText: widget.hint,
              hintStyle: phone ? textStyle.copyWith(color: JitanColors.inkMuted) : JitanMobileTextStyles.fieldHint,
              filled: !lined,
              fillColor: JitanColors.surface,
              contentPadding: lined
                  ? const EdgeInsets.symmetric(vertical: 12)
                  : EdgeInsets.symmetric(horizontal: phone ? 16 : 13, vertical: 15),
              enabledBorder: lined
                  ? (hasError ? line(errorColor, 1.5) : line(JitanColors.inputBorder, 1))
                  : hasError
                  ? border(errorColor, 1.5)
                  : border(JitanColors.inputBorder, 1),
              focusedBorder: lined
                  ? (hasError ? line(errorColor, 1.5) : line(JitanColors.ink, 1))
                  : hasError
                  ? border(errorColor, 1.5)
                  : border(JitanColors.ink, 1),
              suffixIconConstraints: lined ? const BoxConstraints.tightFor(width: 44, height: 44) : null,
              suffixIcon: IconButton(
                padding: lined ? EdgeInsets.zero : null,
                alignment: lined ? Alignment.centerRight : Alignment.center,
                tooltip: _obscured ? widget.showLabel : widget.hideLabel,
                icon: Icon(
                  _obscured ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                  size: phone ? 20 : 18,
                  color: JitanColors.inkMuted,
                ),
                onPressed: () => setState(() => _obscured = !_obscured),
              ),
            ),
          ),
        ),
        if (hasError) ...[
          SizedBox(height: phone ? 8 : 6),
          Semantics(
            liveRegion: true,
            child: Text(
              widget.error!,
              style: phone
                  ? JitanMobileTextStyles.detail.copyWith(color: errorColor)
                  : JitanMobileTextStyles.fieldError,
            ),
          ),
        ],
      ],
    );
  }
}

/// A labelled text field in the mobile form style (Figma "Field / Employee
/// code"): white, 50 px, radius 14. With [lined] it stands on a thin line
/// instead, as [PasswordField.lined] (Figma `1879:2`, 2026-12-21).
class LabeledTextField extends StatelessWidget {
  const LabeledTextField({
    super.key,
    required this.controller,
    required this.label,
    required this.hint,
    this.textInputAction,
    this.onSubmitted,
    this.autofillHints,
    this.onChanged,
    this.lined = false,
  });

  final TextEditingController controller;
  final String label;
  final String hint;
  final bool lined;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onSubmitted;
  final ValueChanged<String>? onChanged;
  final Iterable<String>? autofillHints;

  @override
  Widget build(BuildContext context) {
    OutlineInputBorder border(Color color) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: color),
    );
    UnderlineInputBorder line(Color color) => UnderlineInputBorder(borderSide: BorderSide(color: color));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: JitanMobileTextStyles.label),
        SizedBox(height: lined ? 0 : 8),
        SizedBox(
          height: lined ? 45 : 52,
          child: TextField(
            controller: controller,
            autocorrect: false,
            enableSuggestions: false,
            textCapitalization: TextCapitalization.characters,
            textInputAction: textInputAction,
            onSubmitted: onSubmitted,
            onChanged: onChanged,
            autofillHints: autofillHints,
            style: JitanMobileTextStyles.rowText,
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: JitanMobileTextStyles.rowText.copyWith(color: JitanColors.inkMuted),
              filled: !lined,
              fillColor: JitanColors.surface,
              contentPadding: lined ? const EdgeInsets.symmetric(vertical: 12) : const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
              enabledBorder: lined ? line(JitanColors.inputBorder) : border(JitanColors.inputBorder),
              focusedBorder: lined ? line(JitanColors.ink) : border(JitanColors.ink),
            ),
          ),
        ),
      ],
    );
  }
}
