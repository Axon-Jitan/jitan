import 'package:flutter/material.dart';

import '../theme/jitan_colors.dart';
import '../theme/jitan_text_styles.dart';

/// A few views of one list as plain words, the chosen one dark with a thin
/// line under it (Figma `1669:2` "All 11 · Active 10 · Inactive 1"): no
/// track and no boxes, so the list below stays the subject. Each can carry
/// how many it holds.
class JitanTextTabs<T> extends StatelessWidget {
  const JitanTextTabs({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
    this.counts,
    this.height = 40,
  });

  /// Each choice and its label, in order.
  final List<(T, String)> options;
  final T value;
  final ValueChanged<T> onChanged;

  /// How many each choice holds, shown quietly after its label.
  final Map<T, int>? counts;
  final double height;

  /// Narrower than its choices (a phone), the line scrolls sideways.
  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 14,
      children: [
        for (final (option, label) in options)
          _Tab(
            label: label,
            count: counts?[option],
            height: height,
            selected: option == value,
            onTap: () => onChanged(option),
          ),
      ],
    ),
  );
}

class _Tab extends StatelessWidget {
  const _Tab({required this.label, required this.selected, required this.onTap, required this.height, this.count});

  final String label;
  final int? count;
  final double height;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    child: Material(
      type: MaterialType.transparency,
      child: InkWell(
        borderRadius: BorderRadius.circular(6),
        hoverColor: Colors.transparent,
        onTap: selected ? null : onTap,
        child: Container(
          height: height,
          padding: const EdgeInsets.symmetric(horizontal: 6),
          alignment: Alignment.center,
          child: DecoratedBox(
            // The line belongs to the words: as wide as they are.
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(color: selected ? JitanColors.ink : Colors.transparent, width: 2),
              ),
            ),
            child: SizedBox(
              height: height,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 6,
                children: [
                  Text(
                    label,
                    style: JitanTextStyles.tableCell.copyWith(
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                      color: selected ? JitanColors.ink : JitanColors.inkMuted,
                    ),
                  ),
                  if (count case final count?)
                    Text(
                      '$count',
                      style: JitanTextStyles.tableCell.copyWith(
                        fontSize: 13,
                        color: selected ? JitanColors.inkMuted : JitanColors.disabledText,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
