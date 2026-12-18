import 'package:flutter/material.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../l10n/admin_text_keys.dart';
import 'dashboard_card.dart';
import 'dashboard_tap_row.dart';

/// The heading of a Dashboard card that can be folded (Figma V10.3, V10.5):
/// its title with a quiet note beside it, or under it with [noteBelow],
/// then [trailing] (a total) and a chevron that folds or unfolds it (V11).
class DashboardFoldHeader extends StatelessWidget {
  const DashboardFoldHeader({
    super.key,
    required this.title,
    required this.note,
    required this.folded,
    required this.onFold,
    this.noteBelow = false,
    this.trailing,
  });

  final String title;
  final String note;
  final bool folded;
  final ValueChanged<bool> onFold;
  final bool noteBelow;

  /// Shown before Fold while the card is open; under the note when narrow.
  final Widget? trailing;

  /// Below this width [trailing] goes under the note.
  static const _trailingBesideFrom = 420.0;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, constraints) => _build(context, constraints.maxWidth));

  Widget _build(BuildContext context, double width) {
    final extra = folded ? null : trailing;
    final beside = width >= _trailingBesideFrom;
    final titleText = Semantics(header: true, child: Text(title, style: DashboardCard.titleStyle));
    final noteText = Text(note, maxLines: noteBelow ? 2 : 1, overflow: TextOverflow.ellipsis, style: DashboardCard.noteStyle);
    return Row(
      crossAxisAlignment: noteBelow ? CrossAxisAlignment.start : CrossAxisAlignment.center,
      children: [
        Expanded(
          child: noteBelow
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 4,
                  children: [titleText, noteText, if (extra != null && !beside) extra],
                )
              : Wrap(
                  spacing: 10,
                  runSpacing: 2,
                  crossAxisAlignment: WrapCrossAlignment.end,
                  children: [titleText, noteText],
                ),
        ),
        if (extra != null && (beside || !noteBelow)) ...[
          const SizedBox(width: 12),
          Padding(padding: const EdgeInsets.only(top: 7), child: extra),
        ],
        // A quiet chevron (Figma V11); its name is said and shown on hover.
        IconButton(
          onPressed: () => onFold(!folded),
          tooltip: context.t(folded ? AdminTextKeys.dashboardUnfold : AdminTextKeys.dashboardFold),
          icon: Icon(folded ? Icons.expand_more : Icons.expand_less, size: 20),
          color: JitanColors.inkMuted,
          visualDensity: VisualDensity.compact,
          style: IconButton.styleFrom(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(DashboardTapRow.radius)),
          ),
        ),
      ],
    );
  }
}
