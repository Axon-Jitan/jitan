import 'package:flutter/material.dart';

import '../theme/jitan_colors.dart';

/// An on/off switch (Figma `1801:2`, Customise the Dashboard): a 36 × 20
/// track, ink when on and faint when off, its white knob sliding across.
/// Without [onChanged] it is fixed: greyed, and it can't be changed.
class JitanToggle extends StatelessWidget {
  const JitanToggle({super.key, required this.value, required this.onChanged, this.semanticLabel});

  final bool value;
  final ValueChanged<bool>? onChanged;

  /// What it switches, for screen readers when no label is next to it.
  final String? semanticLabel;

  static const width = 36.0;
  static const height = 20.0;
  static const _knob = 16.0;
  static const _duration = Duration(milliseconds: 160);

  @override
  Widget build(BuildContext context) {
    final onChanged = this.onChanged;
    final track = switch ((onChanged, value)) {
      (null, _) => JitanColors.ink.withValues(alpha: 0.35),
      (_, true) => JitanColors.ink,
      (_, false) => JitanColors.ink.withValues(alpha: 0.14),
    };
    const shape = StadiumBorder();
    return Semantics(
      toggled: value,
      enabled: onChanged != null,
      label: semanticLabel,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          customBorder: shape,
          onTap: onChanged == null ? null : () => onChanged(!value),
          child: AnimatedContainer(
            duration: _duration,
            curve: Curves.easeOut,
            width: width,
            height: height,
            padding: const EdgeInsets.all((height - _knob) / 2),
            decoration: ShapeDecoration(color: track, shape: shape),
            child: AnimatedAlign(
              duration: _duration,
              curve: Curves.easeOut,
              alignment: value ? Alignment.centerRight : Alignment.centerLeft,
              child: const SizedBox.square(
                dimension: _knob,
                child: DecoratedBox(decoration: BoxDecoration(color: JitanColors.surface, shape: BoxShape.circle)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
