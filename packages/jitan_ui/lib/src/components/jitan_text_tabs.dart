import 'package:flutter/material.dart';

import '../theme/jitan_colors.dart';
import '../theme/jitan_text_styles.dart';
import 'jitan_select_field.dart';

/// A few views of one list as plain words, the chosen one dark with a thin
/// line under it (Figma `1669:2` "All 11 · Active 10 · Inactive 1"): no
/// track and no boxes, so the list below stays the subject. Each can carry
/// how many it holds. The rarer views sit behind a last tab, [more], that
/// opens a menu (Figma `HR / Time records V3 — More menu`).
class JitanTextTabs<T> extends StatelessWidget {
  const JitanTextTabs({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
    this.counts,
    this.countBadges = false,
    this.more,
    this.height = 40,
  });

  /// A last tab that opens a menu of further choices: "More" until one of
  /// them is chosen, then that choice's label, dark with the line under it.
  final ({String label, List<(T, String)> options})? more;

  /// Each choice and its label, in order.
  final List<(T, String)> options;
  final T value;
  final ValueChanged<T> onChanged;

  /// How many each choice holds, shown quietly after its label.
  final Map<T, int>? counts;

  /// The counts in a small soft pill instead of plain digits (Figma
  /// `1762:2` "Inside now 2"), for a count that matters right now.
  final bool countBadges;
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
            countBadge: countBadges,
            height: height,
            selected: option == value,
            onTap: () => onChanged(option),
          ),
        if (more case final more?)
          _MoreTab<T>(label: more.label, options: more.options, value: value, height: height, onChanged: onChanged),
      ],
    ),
  );
}

/// The tab that opens the menu of the other choices.
class _MoreTab<T> extends StatefulWidget {
  const _MoreTab({
    required this.label,
    required this.options,
    required this.value,
    required this.height,
    required this.onChanged,
  });

  final String label;
  final List<(T, String)> options;
  final T value;
  final double height;
  final ValueChanged<T> onChanged;

  @override
  State<_MoreTab<T>> createState() => _MoreTabState<T>();
}

class _MoreTabState<T> extends State<_MoreTab<T>> {
  final _menu = MenuController();

  static const _menuWidth = 220.0;
  static const _menuInset = 6.0;

  @override
  Widget build(BuildContext context) {
    final chosen = widget.options.where((o) => o.$1 == widget.value).firstOrNull;
    return MenuAnchor(
      controller: _menu,
      alignmentOffset: const Offset(0, 2),
      style: jitanMenuStyle(_menuWidth),
      menuChildren: [
        for (final (option, label) in widget.options)
          JitanMenuItem(
            label: label,
            selected: option == widget.value,
            width: _menuWidth - _menuInset * 2,
            onPressed: () => widget.onChanged(option),
          ),
      ],
      builder: (context, menu, _) => _Tab(
        label: chosen?.$2 ?? widget.label,
        height: widget.height,
        selected: chosen != null,
        opens: true,
        onTap: () => menu.isOpen ? menu.close() : menu.open(),
      ),
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab({
    required this.label,
    required this.selected,
    required this.onTap,
    required this.height,
    this.count,
    this.countBadge = false,
    this.opens = false,
  });

  final String label;

  /// Opens a menu: a small chevron follows, and it can be pressed while chosen.
  final bool opens;
  final int? count;
  final bool countBadge;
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
        onTap: selected && !opens ? null : onTap,
        child: Container(
          height: height,
          padding: const EdgeInsets.symmetric(horizontal: 6),
          alignment: Alignment.center,
          child: DecoratedBox(
            // The line belongs to the words: as wide as they are.
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: selected ? JitanColors.ink : Colors.transparent, width: 2)),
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
                  if (count case final count? when countBadge)
                    DecoratedBox(
                      decoration: BoxDecoration(color: JitanColors.inputFill, borderRadius: BorderRadius.circular(10)),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        child: Text(
                          '$count',
                          style: JitanTextStyles.tableCell.copyWith(fontSize: 12, fontWeight: FontWeight.w500, color: JitanColors.ink),
                        ),
                      ),
                    )
                  else if (count case final count?)
                    Text(
                      '$count',
                      style: JitanTextStyles.tableCell.copyWith(
                        fontSize: 13,
                        color: selected ? JitanColors.inkMuted : JitanColors.disabledText,
                      ),
                    ),
                  if (opens)
                    Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 16,
                      color: selected ? JitanColors.ink : JitanColors.inkMuted,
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
