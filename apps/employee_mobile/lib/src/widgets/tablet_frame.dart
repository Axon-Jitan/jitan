import 'package:flutter/material.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../today/today_widgets.dart';
import 'employee_nav_rail.dart';

/// Where a page sits on a tablet (Figma `1919:81`, product owner
/// 2026-12-22). On a phone nothing changes. On a tablet the page is a
/// centred column instead of stretching across; held sideways, the tab bar
/// becomes a rail down the left, and a page with a [side] shows it in a
/// second pane on the right (Home's day, Period's chosen day).
class TabletFrame extends StatelessWidget {
  const TabletFrame({
    super.key,
    required this.bar,
    required this.builder,
    this.width = columnWidth,
    this.side,
    this.compact = false,
    this.sideScrolls = true,
  });

  /// The tab bar, or `null` on a page without one.
  final Widget? bar;

  /// The page, given the tab bar it still has to show at its bottom: `null`
  /// when it moved to the rail.
  final Widget Function(BuildContext context, Widget? bar) builder;

  /// The column's widest.
  final double width;

  /// The second pane, beside the column when held sideways.
  final Widget? side;

  /// Sign-in, setup and their errors: a short column in the middle of the
  /// screen, its button under the content instead of at the screen's foot.
  final bool compact;

  /// `false` for a [side] that scrolls itself.
  final bool sideScrolls;

  static const columnWidth = 520.0;
  static const _compactHeight = 680.0;

  /// A tablet: its short side is at least 600, as Android counts it.
  static bool isTablet(BuildContext context) => MediaQuery.sizeOf(context).shortestSide >= 600;

  /// A tablet held sideways: the tab bar is a rail.
  static bool hasRail(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    return size.shortestSide >= 600 && size.width > size.height;
  }

  @override
  Widget build(BuildContext context) {
    if (!isTablet(context)) return builder(context, bar);
    final rail = switch (bar) {
      final EmployeeNavBar bar when hasRail(context) => bar,
      _ => null,
    };
    if (rail == null) {
      final column = ConstrainedBox(
        constraints: BoxConstraints(maxWidth: width, maxHeight: compact ? _compactHeight : double.infinity),
        child: builder(context, bar),
      );
      return compact ? Center(child: column) : Align(alignment: Alignment.topCenter, child: column);
    }
    const edge = VerticalDivider(width: 1, thickness: 1, color: JitanColors.inputBorder);
    final page = builder(context, null);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        EmployeeNavRail(items: rail.items),
        edge,
        if (side case final side?) ...[
          SizedBox(width: width, child: page),
          edge,
          Expanded(
            child: sideScrolls
                ? SingleChildScrollView(padding: const EdgeInsets.fromLTRB(48, 48, 48, 24), child: side)
                : Padding(padding: const EdgeInsets.fromLTRB(24, 26, 24, 0), child: side),
          ),
        ] else
          Expanded(
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(constraints: BoxConstraints(maxWidth: width), child: page),
            ),
          ),
      ],
    );
  }
}
