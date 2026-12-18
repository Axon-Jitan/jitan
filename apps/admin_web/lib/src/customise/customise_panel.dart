import 'package:flutter/material.dart';
import 'package:jitan_ui/jitan_ui.dart';

/// One switch of a [CustomisePanel]: [value] `null` is always shown, and its
/// switch can't be turned off. [note] is the quiet line under the name.
typedef CustomiseChoice<T> = ({T? value, String name, String? note});

/// A heading and the switches under it.
typedef CustomiseGroup<T> = ({String title, List<CustomiseChoice<T>> choices});

/// The side panel that chooses what a page shows (Figma: the Dashboard's
/// cards `1801:2`, Time records' columns `1807:2`, Reports' columns
/// `1807:1713`): headings with a switch per choice, Restore default at the
/// left of Done. A change shows on the page behind at once; nothing to drag,
/// the order stays the page's.
class CustomisePanel<T> extends StatefulWidget {
  const CustomisePanel({
    super.key,
    required this.title,
    required this.note,
    required this.groups,
    required this.on,
    required this.defaults,
    required this.onChanged,
    required this.restoreLabel,
    required this.doneLabel,
    this.dimOff = false,
  });

  final String title;
  final String note;
  final List<CustomiseGroup<T>> groups;

  /// What is switched on now, and what Restore default switches on.
  final Set<T> on;
  final Set<T> defaults;

  /// Every change, as the whole set switched on.
  final ValueChanged<Set<T>> onChanged;

  final String restoreLabel;
  final String doneLabel;

  /// Whether a name switched off turns grey, as the Dashboard's cards do
  /// (`1801:2`); columns stay dark (`1807:2`).
  final bool dimOff;

  /// As wide as Figma's sheet; the whole width on a phone.
  static const width = 440.0;

  static final _hairline = JitanColors.ink.withValues(alpha: 0.07);
  static final _note = JitanTextStyles.tableCell.copyWith(fontSize: 12, color: JitanColors.inkMuted);

  @override
  State<CustomisePanel<T>> createState() => _CustomisePanelState<T>();
}

class _CustomisePanelState<T> extends State<CustomisePanel<T>> {
  late var _on = {...widget.on};

  void _set(Set<T> on) {
    setState(() => _on = on);
    widget.onChanged({...on});
  }

  bool get _isDefault => _on.length == widget.defaults.length && _on.containsAll(widget.defaults);

  @override
  Widget build(BuildContext context) => JitanSidePanel(
    title: widget.title,
    subtitle: widget.note,
    panelWidth: CustomisePanel.width,
    onClose: () => Navigator.of(context).pop(),
    body: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, group) in widget.groups.indexed) ...[
          Padding(
            padding: EdgeInsets.only(top: i == 0 ? 0 : 24, bottom: 6),
            child: Semantics(header: true, child: Text(group.title, style: CustomisePanel._note)),
          ),
          for (final (j, choice) in group.choices.indexed) ...[
            if (j > 0) SizedBox(height: 1, child: ColoredBox(color: CustomisePanel._hairline)),
            _row(choice),
          ],
        ],
      ],
    ),
    leadingActions: [
      TextButton(
        onPressed: _isDefault ? null : () => _set({...widget.defaults}),
        // Its words on the panel's edge, as in Figma.
        style: TextButton.styleFrom(foregroundColor: JitanColors.inkMuted, padding: EdgeInsets.zero),
        child: Text(widget.restoreLabel),
      ),
    ],
    actions: [
      JitanPrimaryButton(label: widget.doneLabel, color: JitanColors.ink, onPressed: () => Navigator.of(context).pop()),
    ],
  );

  Widget _row(CustomiseChoice<T> choice) {
    final value = choice.value;
    final on = value == null || _on.contains(value);
    final toggle = value == null ? null : (bool v) => _set(v ? {..._on, value} : ({..._on}..remove(value)));
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    choice.name,
                    style: JitanTextStyles.tableCell.copyWith(
                        fontWeight: FontWeight.w500,
                        color: on || !widget.dimOff ? JitanColors.ink : JitanColors.ink.withValues(alpha: 0.55),
                      ),
                  ),
                  if (choice.note case final note?) Text(note, style: CustomisePanel._note),
                ],
              ),
            ),
            const SizedBox(width: 16),
            JitanToggle(value: on, onChanged: toggle),
          ],
        ),
      ),
    );
  }
}
