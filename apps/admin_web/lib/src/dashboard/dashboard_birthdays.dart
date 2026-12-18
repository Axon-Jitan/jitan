import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../app/admin_routes.dart';
import '../l10n/admin_text_keys.dart';
import 'dashboard_card.dart';
import 'dashboard_text.dart';
import 'dashboard_person_row.dart';
import 'dashboard_tap_row.dart';

/// "Birthdays this week" (Figma V10.2 `1782:2`): who has a birthday in the
/// next 7 days, soonest first, one line each with "Today" or the day ("Tue
/// 3 Nov") and a 🎂 on today's. Two rows until HR asks for all; only shown
/// when there is someone. A row opens the employee.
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

  bool _isToday(DateTime date) {
    final today = widget.today;
    return date.year == today.year && date.month == today.month && date.day == today.day;
  }

  String _day(BuildContext context, DateTime date) =>
      _isToday(date) ? context.t(AdminTextKeys.dashboardBirthdayToday) : DashboardText.shortDate(context, date);

  @override
  Widget build(BuildContext context) {
    final birthdays = widget.birthdays;
    final folds = birthdays.length > DashboardBirthdays.foldedRows;
    return DashboardCard(
      padding: const EdgeInsets.only(top: 24, bottom: 8),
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
          for (final (i, b) in (_all ? birthdays : birthdays.take(DashboardBirthdays.foldedRows)).indexed) ...[
            if (i > 0)
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 24),
                child: Divider(height: 1, color: JitanColors.inputBorder),
              ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: DashboardTapRow(
              onTap: () => context.go(AdminRoutes.employeesOf(b.code)),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 11),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        [
                          DashboardPersonRow.nameOf(b.firstName, b.lastName, b.code),
                          if (_isToday(b.date)) DashboardPersonRow.cake,
                        ].join(' '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: JitanTextStyles.tableCell.copyWith(fontWeight: FontWeight.w500),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      _day(context, b.date),
                      style: JitanTextStyles.tableCell.copyWith(
                        fontWeight: FontWeight.w500,
                        color: _isToday(b.date) ? JitanColors.ink : JitanColors.inkMuted,
                      ),
                    ),
                    const SizedBox(width: 6),
                    const Icon(Icons.chevron_right, size: 18, color: JitanColors.disabledText),
                  ],
                ),
              ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
