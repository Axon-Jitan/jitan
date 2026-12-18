import 'package:flutter/material.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../l10n/admin_text_keys.dart';
import 'dashboard_card.dart';
import 'dashboard_card_choice.dart';
import 'dashboard_hairline.dart';

/// Customise the Dashboard (Figma `1801:2`, phone `1801:969`): every card
/// under the page's three levels, each with its switch. Right now is always
/// shown. A change shows on the page behind at once; Done closes, Restore
/// default switches every card back on. The order stays the page's: cards
/// sit in pairs, so there is nothing to drag.
class DashboardCustomisePanel extends StatefulWidget {
  const DashboardCustomisePanel({super.key, required this.hidden, required this.onChanged});

  final Set<DashboardCardChoice> hidden;

  /// Every change, as the whole set of cards switched off.
  final ValueChanged<Set<DashboardCardChoice>> onChanged;

  /// As wide as Figma's sheet; the whole width on a phone.
  static const width = 440.0;

  @override
  State<DashboardCustomisePanel> createState() => _DashboardCustomisePanelState();
}

/// A card's name, and what it says under it when it may hide itself.
typedef _Card = ({DashboardCardChoice? card, String name, String? note});

class _DashboardCustomisePanelState extends State<DashboardCustomisePanel> {
  late var _hidden = {...widget.hidden};

  void _set(Set<DashboardCardChoice> hidden) {
    setState(() => _hidden = hidden);
    widget.onChanged({...hidden});
  }

  List<(String, List<_Card>)> _levels(BuildContext context) {
    _Card card(DashboardCardChoice? card, String nameKey, [String? noteKey]) =>
        (card: card, name: context.t(nameKey), note: noteKey == null ? null : context.t(noteKey));
    return [
      (context.t(AdminTextKeys.dashboardTodaySection), [
        card(null, AdminTextKeys.dashboardRightNow, AdminTextKeys.dashboardCustomiseAlways),
        card(DashboardCardChoice.timeline, AdminTextKeys.dashboardTimelineTitle),
        card(DashboardCardChoice.needs, AdminTextKeys.dashboardAttention, AdminTextKeys.dashboardCustomiseWhenWaits),
        card(DashboardCardChoice.birthdays, AdminTextKeys.dashboardBirthdays, AdminTextKeys.dashboardCustomiseWhenBirthdays),
      ]),
      (context.t(AdminTextKeys.dashboardPeriodLevel), [
        card(DashboardCardChoice.worked, AdminTextKeys.dashboardWorkedTitle),
        card(DashboardCardChoice.overUnder, AdminTextKeys.dashboardOverUnderTitle),
        card(DashboardCardChoice.shares, AdminTextKeys.dashboardByGroup),
        card(DashboardCardChoice.projects, AdminTextKeys.dashboardProjectsTitle),
        card(DashboardCardChoice.where, AdminTextKeys.dashboardWhereTitle),
      ]),
      (context.t(AdminTextKeys.dashboardCompanySection), [
        card(DashboardCardChoice.company, AdminTextKeys.dashboardCompanyTitle),
        card(DashboardCardChoice.changes, AdminTextKeys.dashboardChangesTitle),
      ]),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final levels = _levels(context);
    return JitanSidePanel(
      title: context.t(AdminTextKeys.dashboardCustomiseTitle),
      subtitle: context.t(AdminTextKeys.dashboardCustomiseNote),
      panelWidth: DashboardCustomisePanel.width,
      onClose: () => Navigator.of(context).pop(),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, (level, cards)) in levels.indexed) ...[
            Padding(
              padding: EdgeInsets.only(top: i == 0 ? 0 : 24, bottom: 6),
              child: Semantics(
                header: true,
                child: Text(level, style: DashboardCard.noteStyle.copyWith(fontSize: 12)),
              ),
            ),
            for (final (j, card) in cards.indexed) ...[
              if (j > 0) const DashboardHairline(),
              _row(card),
            ],
          ],
        ],
      ),
      leadingActions: [
        TextButton(
          onPressed: _hidden.isEmpty ? null : () => _set({}),
          // Its words on the panel's edge, as in Figma.
          style: TextButton.styleFrom(foregroundColor: JitanColors.inkMuted, padding: EdgeInsets.zero),
          child: Text(context.t(AdminTextKeys.dashboardCustomiseRestore)),
        ),
      ],
      actions: [
        JitanPrimaryButton(
          label: context.t(AdminTextKeys.dashboardCustomiseDone),
          color: JitanColors.ink,
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }

  Widget _row(_Card card) {
    final choice = card.card;
    final on = choice == null || !_hidden.contains(choice);
    final toggle = choice == null
        ? null
        : (bool value) => _set(value ? ({..._hidden}..remove(choice)) : {..._hidden, choice});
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
                    card.name,
                    style: JitanTextStyles.tableCell.copyWith(
                      fontWeight: FontWeight.w500,
                      color: on ? JitanColors.ink : JitanColors.ink.withValues(alpha: 0.55),
                    ),
                  ),
                  if (card.note case final note?)
                    Text(note, style: DashboardCard.noteStyle.copyWith(fontSize: 12)),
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
