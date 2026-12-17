import 'package:flutter/material.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../l10n/admin_text_keys.dart';
import 'dashboard_card.dart';

/// The heading of a Dashboard card that can be folded (Figma V10.3): its
/// title, a quiet note beside it (under it when there is no room) and Fold
/// or Unfold at the right.
class DashboardFoldHeader extends StatelessWidget {
  const DashboardFoldHeader({super.key, required this.title, required this.note, required this.folded, required this.onFold});

  final String title;
  final String note;
  final bool folded;
  final ValueChanged<bool> onFold;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Wrap(
          spacing: 10,
          runSpacing: 2,
          crossAxisAlignment: WrapCrossAlignment.end,
          children: [
            Semantics(header: true, child: Text(title, style: DashboardCard.titleStyle)),
            Text(note, maxLines: 1, overflow: TextOverflow.ellipsis, style: DashboardCard.noteStyle),
          ],
        ),
      ),
      TextButton(
        onPressed: () => onFold(!folded),
        style: TextButton.styleFrom(
          foregroundColor: JitanColors.inkMuted,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          minimumSize: const Size(0, 32),
          textStyle: DashboardCard.noteStyle.copyWith(fontWeight: FontWeight.w500),
        ),
        child: Text(context.t(folded ? AdminTextKeys.dashboardUnfold : AdminTextKeys.dashboardFold)),
      ),
    ],
  );
}
