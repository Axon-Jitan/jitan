import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../app/admin_routes.dart';
import '../l10n/admin_text_keys.dart';
import '../period/chosen_period.dart';
import '../time_records/time_record_status_filter.dart';
import 'dashboard_card.dart';
import 'dashboard_person_row.dart';
import 'dashboard_tap_row.dart';
import 'dashboard_text.dart';

/// What waits for HR (Figma V10.2 `1782:2`): one quiet line per thing with
/// its count at the right, corrections and days to review in vermilion.
/// A row about records opens them in Time records or Employees; a row about
/// people opens under itself and names them, each opening their employee.
/// When Jitan could not complete its own lists, one more row says so and
/// opens them. Not shown when nothing waits ([hasAny], product owner,
/// 2026-12-17: a card with nothing in it is left out, like Birthdays).
///
/// [foldedRows] rows at most until HR asks for the rest with "And 2 more";
/// the heading counts everything waiting, the sum of the rows (V11).
class DashboardAttention extends StatefulWidget {
  const DashboardAttention({super.key, required this.dashboard, required this.period, required this.today});

  final Dashboard dashboard;

  /// The Dashboard's period: the days to review are counted in it.
  final ChosenPeriod period;
  final DateTime today;

  /// Time records shows at most this many days at once.
  static const _maxDays = TimeRecordList.maxPeriodDays;

  /// The days to review of [period] in Time records: a longer period opens
  /// its last [TimeRecordList.maxPeriodDays] days.
  static (DateTime, DateTime) reviewDays(ChosenPeriod period) {
    final to = DateTime(period.to.year, period.to.month, period.to.day);
    final earliest = DateTime(to.year, to.month, to.day - (_maxDays - 1));
    final from = DateTime(period.from.year, period.from.month, period.from.day);
    return (from.isBefore(earliest) ? earliest : from, to);
  }

  /// Rows shown before "See all".
  static const foldedRows = 5;

  /// Whether anything waits for HR: the card is left out otherwise.
  static bool hasAny(Dashboard dashboard) {
    final needs = dashboard.needs;
    return !dashboard.setupFinished ||
        [
          dashboard.correctionsWaiting,
          dashboard.toReview,
          dashboard.employeesNotSetUp,
          needs.resetPending.count,
          needs.withoutGroupOrSchedule.count,
          needs.needsScheduleSource.count,
          needs.addedAfterwards.count,
        ].any((n) => n > 0);
  }

  @override
  State<DashboardAttention> createState() => _DashboardAttentionState();
}

/// One Needs you row: what it counts, and either the page it opens or the
/// names it opens under itself.
typedef _Need = ({String title, int count, bool urgent, String? path, List<({String name, String note, String path})>? names});

class _DashboardAttentionState extends State<DashboardAttention> {
  bool _all = false;

  /// The row whose names are open.
  String? _open;

  List<_Need> _needs(BuildContext context) {
    final DashboardAttention(:dashboard, :period, :today) = widget;
    final needs = dashboard.needs;
    DateTime date(DateTime d) => DateTime(d.year, d.month, d.day);
    DateTime back(DateTime d, int days) => DateTime(d.year, d.month, d.day - days);
    final (from, to) = DashboardAttention.reviewDays(period);
    List<({String name, String note, String path})> people(DashboardNamed<DashboardEmployee> named) => [
      for (final e in named.items)
        (name: DashboardPersonRow.nameOf(e.firstName, e.lastName, e.code), note: e.code, path: AdminRoutes.employeesOf(e.code)),
    ];
    return <_Need>[
      (
        title: context.t(AdminTextKeys.dashboardCorrections),
        count: dashboard.correctionsWaiting,
        urgent: true,
        // The days the server counts the corrections in.
        path: AdminRoutes.timeRecordsOf(
          status: TimeRecordStatus.pendingReview.wireName,
          from: back(date(today), Dashboard.correctionsDays - 1),
          to: date(today),
        ),
        names: null,
      ),
      (
        title: context.t(AdminTextKeys.dashboardDaysToReview),
        count: dashboard.toReview,
        urgent: true,
        path: AdminRoutes.timeRecordsOf(status: TimeRecordStatusFilter.toReview.wireName, from: from, to: to),
        names: null,
      ),
      (
        title: context.t(AdminTextKeys.dashboardNotSetUp),
        count: dashboard.employeesNotSetUp,
        urgent: false,
        path: AdminRoutes.employeesNotSetUp,
        names: null,
      ),
      (
        title: context.t(AdminTextKeys.dashboardResetPending),
        count: needs.resetPending.count,
        urgent: false,
        path: null,
        names: people(needs.resetPending),
      ),
      (
        title: context.t(AdminTextKeys.dashboardWithoutGroupOrSchedule),
        count: needs.withoutGroupOrSchedule.count,
        urgent: false,
        path: null,
        names: people(needs.withoutGroupOrSchedule),
      ),
      (
        title: context.t(AdminTextKeys.dashboardNeedsScheduleSource),
        count: needs.needsScheduleSource.count,
        urgent: false,
        path: null,
        names: people(needs.needsScheduleSource),
      ),
      (
        title: context.t(AdminTextKeys.dashboardAddedAfterwards),
        count: needs.addedAfterwards.count,
        urgent: false,
        path: null,
        names: [
          for (final entry in needs.addedAfterwards.items)
            (
              name: DashboardPersonRow.nameOf(entry.employee.firstName, entry.employee.lastName, entry.employee.code),
              note: context.t(
                entry.boundary == RegistrationBoundary.start
                    ? AdminTextKeys.dashboardEntryStart
                    : AdminTextKeys.dashboardEntryFinish,
                args: {'date': DashboardText.shortDate(context, entry.date), 'time': entry.time},
              ),
              path: AdminRoutes.timeRecordsOf(
                from: date(entry.date),
                to: date(entry.date),
                search: entry.employee.code,
              ),
            ),
        ],
      ),
    ].where((need) => need.count > 0).toList();
  }

  @override
  Widget build(BuildContext context) {
    final needs = _needs(context);
    final setup = !widget.dashboard.setupFinished;
    final rows = needs.length + (setup ? 1 : 0);
    if (rows == 0) return const SizedBox.shrink();
    // The heading counts what waits, the sum of the rows' numbers (V11).
    final things = needs.fold(setup ? 1 : 0, (sum, need) => sum + need.count);
    final shown = _all ? needs : needs.take(DashboardAttention.foldedRows).toList();
    final folded = rows > DashboardAttention.foldedRows;
    final value = JitanTextStyles.tableCell.copyWith(fontWeight: FontWeight.w500, color: JitanColors.inkMuted);
    final urgent = JitanTextStyles.tableCellStrong.copyWith(color: JitanColors.vermilion);
    return DashboardCard(
      padding: const EdgeInsets.only(top: 24, bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DashboardCard.header(
            title: context.t(AdminTextKeys.dashboardAttention),
            trailing: Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Text(context.tPlural(AdminTextKeys.dashboardAttentionCount, things), style: DashboardCard.noteStyle),
            ),
          ),
          for (final (i, need) in shown.indexed) ...[
            if (i > 0) const _Rule(),
            _Line(
              title: need.title,
              value: DashboardText.number(need.count),
              valueStyle: need.urgent ? urgent : value,
              open: _open == need.title,
              onTap: switch (need.path) {
                final path? => () => context.go(path),
                null => () => setState(() => _open = _open == need.title ? null : need.title),
              },
            ),
            if (_open == need.title && need.names != null) ...[
              for (final name in need.names!)
                Padding(
                  padding: const EdgeInsets.only(left: 40, right: 24),
                  child: DashboardTapRow(
                  onTap: () => context.go(name.path),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(name.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: JitanTextStyles.tableCell),
                        ),
                        const SizedBox(width: 12),
                        Flexible(
                          child: Text(name.note, maxLines: 1, overflow: TextOverflow.ellipsis, style: DashboardCard.noteStyle),
                        ),
                        const SizedBox(width: 6),
                        const Icon(Icons.chevron_right, size: 16, color: JitanColors.disabledText),
                      ],
                    ),
                  ),
                  ),
                ),
              if (need.count > need.names!.length)
                Padding(
                  padding: const EdgeInsets.fromLTRB(40, 4, 24, 6),
                  child: Text(
                    context.tPlural(AdminTextKeys.dashboardMoreNamed, need.count - need.names!.length),
                    style: DashboardCard.noteStyle,
                  ),
                ),
            ],
          ],
          if (setup && (_all || needs.length < DashboardAttention.foldedRows)) ...[
            if (shown.isNotEmpty) const _Rule(),
            _Line(
              title: context.t(AdminTextKeys.dashboardSetupNotFinished),
              value: context.t(AdminTextKeys.dashboardSetupAskIt),
              valueStyle: DashboardCard.noteStyle,
              onTap: () => context.go(AdminRoutes.lists),
            ),
          ],
          if (folded) ...[
            const _Rule(),
            Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
                child: TextButton(
                  onPressed: () => setState(() => _all = !_all),
                  style: TextButton.styleFrom(
                    foregroundColor: JitanColors.inkMuted,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    textStyle: DashboardCard.noteStyle.copyWith(fontWeight: FontWeight.w500),
                  ),
                  child: Text(
                    _all
                        ? context.t(AdminTextKeys.dashboardShowFewer)
                        : context.tPlural(AdminTextKeys.dashboardMoreNamed, rows - DashboardAttention.foldedRows),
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

class _Rule extends StatelessWidget {
  const _Rule();

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.symmetric(horizontal: 24),
    child: Divider(height: 1, color: JitanColors.inputBorder),
  );
}

class _Line extends StatelessWidget {
  const _Line({required this.title, required this.value, required this.valueStyle, required this.onTap, this.open = false});

  final String title;
  final String value;
  final TextStyle valueStyle;
  final VoidCallback onTap;
  final bool open;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 24),
    child: DashboardTapRow(
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 11),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: JitanTextStyles.tableCell.copyWith(fontWeight: FontWeight.w500),
            ),
          ),
          const SizedBox(width: 12),
          Text(value, style: valueStyle),
          const SizedBox(width: 6),
          Icon(open ? Icons.expand_more : Icons.chevron_right, size: 18, color: JitanColors.disabledText),
        ],
      ),
    ),
    ),
  );
}
