import 'package:flutter/material.dart';
import 'package:jitan_core/jitan_core.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../l10n/admin_text_keys.dart';
import 'dashboard_card.dart';
import 'dashboard_hairline.dart';
import 'dashboard_text.dart';

/// Recent changes (Figma V11 `1799:2`): what HR and Admin changed last, as
/// short sentences with a quiet time, newest first. The server picks the
/// changes and leaves out what the viewer may not see; this card only words
/// them. There is no page of every change, so no link.
class DashboardChangesCard extends StatelessWidget {
  const DashboardChangesCard({super.key, required this.changes, required this.now});

  final List<DashboardChange> changes;
  final DateTime now;

  /// The lines this website can word; a change it doesn't know is left out.
  static List<DashboardChange> known(List<DashboardChange> changes) => [
    for (final c in changes)
      if (AdminTextKeys.dashboardChangeSentences.containsKey(c.kind)) c,
  ];

  @override
  Widget build(BuildContext context) => DashboardCard(
    padding: const EdgeInsets.fromLTRB(28, 24, 28, 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(context.t(AdminTextKeys.dashboardChangesTitle), style: DashboardCard.titleStyle),
        ),
        const SizedBox(height: 4),
        Text(context.t(AdminTextKeys.dashboardChangesNote), style: DashboardCard.noteStyle),
        const SizedBox(height: 16),
        for (final change in known(changes)) ...[
          const DashboardHairline(),
          _line(context, change),
        ],
        const DashboardHairline(),
      ],
    ),
  );

  Widget _line(BuildContext context, DashboardChange change) {
    final sentence = context.t(
      AdminTextKeys.dashboardChangeSentences[change.kind]!,
      args: {'actor': change.actor, 'person': change.person ?? '', 'name': change.name ?? ''},
    );
    final when = _when(context, change);
    return Semantics(
      label: '$sentence, $when',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 11),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: Text(sentence, maxLines: 2, overflow: TextOverflow.ellipsis, style: JitanTextStyles.tableCell)),
            const SizedBox(width: 12),
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                when,
                style: DashboardCard.noteStyle.copyWith(fontSize: 12, color: JitanColors.ink.withValues(alpha: 0.45)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// "Today 07:58", "Yesterday 15:20", "Mon 10:04" this week, else "Fri 11 Dec".
  String _when(BuildContext context, DashboardChange change) {
    final today = DateTime.utc(now.year, now.month, now.day);
    final days = today.difference(change.date).inDays;
    return switch (days) {
      0 => context.t(AdminTextKeys.dashboardChangeToday, args: {'time': change.time}),
      1 => context.t(AdminTextKeys.dashboardChangeYesterday, args: {'time': change.time}),
      > 1 && < 7 => '${context.t(CommonTextKeys.weekdayShort[change.date.weekday - 1])} ${change.time}',
      _ => DashboardText.shortDate(context, change.date),
    };
  }
}
