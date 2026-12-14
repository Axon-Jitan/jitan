import 'package:flutter/material.dart';

import '../theme/jitan_colors.dart';
import '../theme/jitan_dimensions.dart';
import '../theme/jitan_text_styles.dart';

/// Opens a [JitanSidePanel] from the right edge (Figma "HR / Locations —
/// Edit location — side panel", 2026-12-11): it slides in over a lightly
/// dimmed page, which stays readable (no blur). Closed by its ✕, Escape or a
/// tap on the page, unless [barrierDismissible] is `false`.
///
/// For looking at or editing one item, and for adding one. Short questions
/// ("Deactivate …?") stay a centred [showJitanModal].
Future<T?> showJitanSidePanel<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  bool barrierDismissible = true,
}) => showGeneralDialog<T>(
  context: context,
  barrierDismissible: barrierDismissible,
  barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
  barrierColor: JitanColors.ink.withValues(alpha: _dim),
  transitionDuration: _duration,
  pageBuilder: (context, _, _) => Align(
    alignment: Alignment.centerRight,
    child: SafeArea(left: false, child: Builder(builder: builder)),
  ),
  transitionBuilder: (context, animation, _, child) {
    final curved = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic);
    return SlideTransition(
      position: Tween(begin: const Offset(1, 0), end: Offset.zero).animate(curved),
      child: child,
    );
  },
);

const _duration = Duration(milliseconds: 260);
const _dim = 0.12;

/// The panel itself: full height at the right edge, [JitanSidePanel.width]
/// wide (the whole width on a phone). A header with the title and the ✕,
/// a body that scrolls, and the actions always at the bottom.
class JitanSidePanel extends StatelessWidget {
  const JitanSidePanel({
    super.key,
    required this.title,
    required this.body,
    this.subtitle,
    this.leading,
    this.actions = const [],
    this.leadingActions = const [],
    this.onClose,
    this.footer,
    this.panelWidth = width,
  });

  static const width = 560.0;
  static const padding = 32.0;

  final String title;
  final String? subtitle;

  /// Before the title, e.g. a company's initials.
  final Widget? leading;
  final Widget body;

  /// Right of the footer (Cancel, Save).
  final List<Widget> actions;

  /// Left of the footer (a quiet "Deactivate").
  final List<Widget> leadingActions;

  /// The ✕ at the top right; `null` hides it (while saving, for example).
  final VoidCallback? onClose;

  /// A line kept above the buttons, outside the scrolling body (a note on
  /// what saving does, for example).
  final Widget? footer;

  /// [width] unless a page needs more room (a report's table).
  final double panelWidth;

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context).width;
    final phone = screen < JitanDimensions.phoneBreakpoint;
    final side = phone ? 20.0 : padding;
    return Material(
      color: JitanColors.surface,
      elevation: 0,
      child: DecoratedBox(
        decoration: const BoxDecoration(
          boxShadow: [BoxShadow(color: Color(0x1F000000), blurRadius: 32, offset: Offset(-8, 0))],
        ),
        child: SizedBox(
          width: phone ? screen : panelWidth,
          height: double.infinity,
          child: ColoredBox(
            color: JitanColors.surface,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(padding: EdgeInsets.fromLTRB(side, side, side - 8, 0), child: _header(context)),
                const SizedBox(height: 20),
                Expanded(
                  child: SingleChildScrollView(padding: EdgeInsets.fromLTRB(side, 0, side, 24), child: body),
                ),
                if (footer case final footer?) Padding(padding: EdgeInsets.fromLTRB(side, 0, side, 4), child: footer),
                if (actions.isNotEmpty || leadingActions.isNotEmpty)
                  Padding(padding: EdgeInsets.fromLTRB(side, 12, side, side), child: _footer()),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _header(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      if (leading case final leading?) ...[
        Padding(padding: const EdgeInsets.only(top: 3), child: leading),
        const SizedBox(width: 14),
      ],
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(header: true, child: Text(title, style: JitanTextStyles.modalTitle)),
            if (subtitle case final subtitle?) ...[
              const SizedBox(height: 4),
              Text(subtitle, style: JitanTextStyles.tableCell.copyWith(color: JitanColors.inkMuted)),
            ],
          ],
        ),
      ),
      const SizedBox(width: 12),
      IconButton(
        tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
        iconSize: 18,
        constraints: const BoxConstraints.tightFor(width: 36, height: 36),
        padding: EdgeInsets.zero,
        onPressed: onClose,
        icon: const Icon(Icons.close, color: JitanColors.ink),
      ),
    ],
  );

  // Wraps instead of overflowing: on a phone the quiet action takes its own line.
  Widget _footer() => Wrap(
    alignment: leadingActions.isEmpty ? WrapAlignment.end : WrapAlignment.spaceBetween,
    crossAxisAlignment: WrapCrossAlignment.center,
    runSpacing: 8,
    children: [
      if (leadingActions.isNotEmpty) Wrap(spacing: 10, children: leadingActions),
      Wrap(spacing: 10, runSpacing: 8, alignment: WrapAlignment.end, children: actions),
    ],
  );
}
