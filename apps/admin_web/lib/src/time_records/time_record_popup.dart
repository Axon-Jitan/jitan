import 'package:flutter/material.dart';
import 'package:jitan_ui/jitan_ui.dart';

/// Every Time records and Reports panel (Figma `1566:*`, `1572:*`, side
/// panels since 2026-12-11): the title and subtitle on top, the [body] in
/// the middle (scrolling when there is more), the [bottom] note and the
/// buttons at the foot. Going from a day to its correction keeps the same
/// panel size.
class TimeRecordPopup extends StatelessWidget {
  const TimeRecordPopup({
    super.key,
    required this.title,
    required this.subtitle,
    required this.body,
    required this.actions,
    this.bottom,
    this.leadingActions = const [],
    this.width = JitanSidePanel.width,
  });

  final String title;
  final String subtitle;
  final List<Widget> body;
  final Widget? bottom;
  final List<Widget> actions;

  /// At the left of the buttons (Reject).
  final List<Widget> leadingActions;

  /// The panel's width: [JitanSidePanel.width] unless a page needs more (a
  /// report's table: 640).
  final double width;

  @override
  Widget build(BuildContext context) => JitanSidePanel(
    title: title,
    subtitle: subtitle,
    panelWidth: width,
    onClose: () => Navigator.of(context).pop(),
    body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: body),
    // A thin line closes the body; the note, when there is one, sits under it.
    footer: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Divider(height: 1, thickness: 1, color: JitanColors.inputBorder),
        if (bottom case final bottom?) Padding(padding: const EdgeInsets.only(top: 16), child: bottom),
      ],
    ),
    leadingActions: leadingActions,
    actions: actions,
  );
}
