import 'package:flutter/material.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../customise/customise_panel.dart';
import '../l10n/admin_text_keys.dart';
import 'dashboard_card_choice.dart';

/// Customise the Dashboard (Figma `1801:2`, phone `1801:969`): every card
/// under the page's three levels, each with its switch. Right now is always
/// shown. A change shows on the page behind at once; Done closes, Restore
/// default switches every card back on. The order stays the page's: cards
/// sit in pairs, so there is nothing to drag.
class DashboardCustomisePanel extends StatelessWidget {
  const DashboardCustomisePanel({super.key, required this.hidden, required this.onChanged});

  final Set<DashboardCardChoice> hidden;

  /// Every change, as the whole set of cards switched off.
  final ValueChanged<Set<DashboardCardChoice>> onChanged;

  @override
  Widget build(BuildContext context) {
    CustomiseChoice<DashboardCardChoice> card(DashboardCardChoice? card, String nameKey, [String? noteKey]) =>
        (value: card, name: context.t(nameKey), note: noteKey == null ? null : context.t(noteKey));
    final all = DashboardCardChoice.values.toSet();
    return CustomisePanel<DashboardCardChoice>(
      title: context.t(AdminTextKeys.dashboardCustomiseTitle),
      note: context.t(AdminTextKeys.dashboardCustomiseNote),
      restoreLabel: context.t(AdminTextKeys.dashboardCustomiseRestore),
      doneLabel: context.t(AdminTextKeys.dashboardCustomiseDone),
      dimOff: true,
      on: all.difference(hidden),
      defaults: all,
      onChanged: (on) => onChanged(all.difference(on)),
      groups: [
        (
          title: context.t(AdminTextKeys.dashboardTodaySection),
          choices: [
            card(null, AdminTextKeys.dashboardRightNow, AdminTextKeys.dashboardCustomiseAlways),
            card(DashboardCardChoice.timeline, AdminTextKeys.dashboardTimelineTitle),
            card(DashboardCardChoice.needs, AdminTextKeys.dashboardAttention, AdminTextKeys.dashboardCustomiseWhenWaits),
            card(DashboardCardChoice.birthdays, AdminTextKeys.dashboardBirthdays, AdminTextKeys.dashboardCustomiseWhenBirthdays),
          ],
        ),
        (
          title: context.t(AdminTextKeys.dashboardPeriodLevel),
          choices: [
            card(DashboardCardChoice.worked, AdminTextKeys.dashboardWorkedTitle),
            card(DashboardCardChoice.overUnder, AdminTextKeys.dashboardOverUnderTitle),
            card(DashboardCardChoice.shares, AdminTextKeys.dashboardByGroup),
            card(DashboardCardChoice.projects, AdminTextKeys.dashboardProjectsTitle),
            card(DashboardCardChoice.where, AdminTextKeys.dashboardWhereTitle),
          ],
        ),
        (
          title: context.t(AdminTextKeys.dashboardCompanySection),
          choices: [
            card(DashboardCardChoice.company, AdminTextKeys.dashboardCompanyTitle),
            card(DashboardCardChoice.changes, AdminTextKeys.dashboardChangesTitle),
          ],
        ),
      ],
    );
  }
}
