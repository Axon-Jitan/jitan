import 'package:flutter/widgets.dart';

import '../theme/jitan_dimensions.dart';
import '../theme/jitan_text_styles.dart';

/// Page title and one-line description (e.g. "Companies" /
/// "View and manage companies in Jitan."), with an optional [action] (e.g.
/// "Add schedule") on the right, or under the text on a phone-sized window.
class JitanPageHeader extends StatelessWidget {
  const JitanPageHeader({super.key, required this.title, this.subtitle, this.action});

  final String title;
  /// Left out where the page's controls say it all (Figma `1668:2`).
  final String? subtitle;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(header: true, child: Text(title, style: JitanTextStyles.pageTitle)),
        if (subtitle case final subtitle?) ...[
          const SizedBox(height: 8),
          Text(subtitle, style: JitanTextStyles.pageSubtitle),
        ],
      ],
    );
    final action = this.action;
    if (action == null) return text;
    return LayoutBuilder(
      builder: (context, constraints) => constraints.maxWidth < JitanDimensions.phoneBreakpoint
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [text, const SizedBox(height: 16), action],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              // The action keeps to two thirds of the line at most, so a wide
              // one (a period between ‹ and ›, and Export) gives way on a narrow
              // window instead of overflowing it.
              children: [
                Expanded(child: text),
                const SizedBox(width: 16),
                Flexible(
                  flex: 2,
                  child: Align(alignment: Alignment.topRight, child: action),
                ),
              ],
            ),
    );
  }
}
