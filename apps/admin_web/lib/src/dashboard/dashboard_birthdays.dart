import 'package:flutter/material.dart';
import 'package:jitan_core/jitan_core.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../l10n/admin_text_keys.dart';
import 'dashboard_card.dart';
import 'dashboard_text.dart';
import 'dashboard_today.dart';

/// "Birthdays this week" (Figma `1773:437`): who has a birthday in the next
/// 7 days, soonest first, "Today 🎂" or the day ("Tue 3 Nov"). Two rows until
/// HR asks for all; only shown when there is someone.
class DashboardBirthdays extends StatefulWidget {
  const DashboardBirthdays({super.key, required this.birthdays, required this.today});

  final List<DashboardBirthday> birthdays;
  final DateTime today;

  /// Rows shown before "See all".
  static const foldedRows = 2;

  @override
  State<DashboardBirthdays> createState() => _DashboardBirthdaysState();
}

class _DashboardBirthdaysState extends State<DashboardBirthdays> {
  bool _all = false;

  String _day(BuildContext context, DateTime date) {
    final today = widget.today;
    if (date.year == today.year && date.month == today.month && date.day == today.day) {
      return '${context.t(AdminTextKeys.dashboardBirthdayToday)} ${DashboardPersonRow.cake}';
    }
    return '${context.t(CommonTextKeys.weekdayShort[date.weekday - 1])} ${date.day} '
        '${context.t(CommonTextKeys.monthShort[date.month - 1])}';
  }

  @override
  Widget build(BuildContext context) {
    final birthdays = widget.birthdays;
    final folds = birthdays.length > DashboardBirthdays.foldedRows;
    return DashboardCard(
      padding: const EdgeInsets.only(top: 24, bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DashboardCard.header(
            title: context.t(AdminTextKeys.dashboardBirthdays),
            link: !folds
                ? null
                : _all
                ? context.t(AdminTextKeys.dashboardShowFewer)
                : context.t(AdminTextKeys.dashboardSeeAll, args: {'count': DashboardText.number(birthdays.length)}),
            chevron: !_all,
            onLink: () => setState(() => _all = !_all),
          ),
          for (final b in _all ? birthdays : birthdays.take(DashboardBirthdays.foldedRows))
            DashboardPersonRow(
              firstName: b.firstName,
              lastName: b.lastName,
              code: b.code,
              trailing: Text(_day(context, b.date), style: DashboardCard.noteStyle.copyWith(color: JitanColors.ink)),
            ),
        ],
      ),
    );
  }
}
