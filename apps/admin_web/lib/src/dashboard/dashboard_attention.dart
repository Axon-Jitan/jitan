import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../app/admin_routes.dart';
import '../l10n/admin_text_keys.dart';
import '../period/chosen_period.dart';
import '../time_records/time_record_status_filter.dart';
import 'dashboard_card.dart';
import 'dashboard_text.dart';

/// What HR can act on, first on the page (Figma `1646:2`): each row says
/// what it is in one quiet line, carries its count in the brand colour and
/// opens the page to do it, already showing what was counted. One calm card
/// when there is nothing (`1650:2`). When Jitan could not complete its own
/// lists, one more row says so and opens them.
class DashboardAttention extends StatelessWidget {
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

  @override
  Widget build(BuildContext context) {
    DateTime date(DateTime d) => DateTime(d.year, d.month, d.day);
    DateTime back(DateTime d, int days) => DateTime(d.year, d.month, d.day - days);
    final (from, to) = reviewDays(period);
    final counted = [
      (
        AdminTextKeys.dashboardCorrections,
        AdminTextKeys.dashboardCorrectionsNote,
        dashboard.correctionsWaiting,
        // The days the server counts the corrections in.
        AdminRoutes.timeRecordsOf(
          status: TimeRecordStatus.pendingReview.wireName,
          from: back(date(today), Dashboard.correctionsDays - 1),
          to: date(today),
        ),
      ),
      (
        AdminTextKeys.dashboardDaysToReview,
        AdminTextKeys.dashboardDaysToReviewNote,
        dashboard.toReview,
        AdminRoutes.timeRecordsOf(status: TimeRecordStatusFilter.toReview.wireName, from: from, to: to),
      ),
      (
        AdminTextKeys.dashboardNotSetUp,
        AdminTextKeys.dashboardNotSetUpNote,
        dashboard.employeesNotSetUp,
        AdminRoutes.employeesNotSetUp,
      ),
    ].where((row) => row.$3 > 0);
    final count = JitanTextStyles.tableCellStrong.copyWith(
      fontSize: 20,
      letterSpacing: -0.3,
      color: JitanColors.vermilion,
    );
    final rows = <({String title, String? note, String value, TextStyle valueStyle, String path})>[
      for (final (title, note, value, path) in counted)
        (
          title: context.t(title),
          note: context.t(note),
          value: DashboardText.number(value),
          valueStyle: count,
          path: path,
        ),
      if (!dashboard.setupFinished)
        (
          title: context.t(AdminTextKeys.dashboardSetupNotFinished),
          note: null,
          value: context.t(AdminTextKeys.dashboardSetupAskIt),
          valueStyle: DashboardCard.noteStyle,
          path: AdminRoutes.lists,
        ),
    ];
    if (rows.isEmpty) {
      return DashboardCard(
        padding: const EdgeInsets.fromLTRB(28, 24, 28, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Semantics(
              header: true,
              child: Text(context.t(AdminTextKeys.dashboardClearTitle), style: DashboardCard.titleStyle),
            ),
            const SizedBox(height: 4),
            Text(context.t(AdminTextKeys.dashboardClearText), style: DashboardCard.noteStyle),
          ],
        ),
      );
    }
    return DashboardCard(
      padding: const EdgeInsets.only(top: 24, bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(28, 0, 28, 10),
            child: Row(
              children: [
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(context.t(AdminTextKeys.dashboardAttention), style: DashboardCard.titleStyle),
                  ),
                ),
                Text(
                  context.tPlural(AdminTextKeys.dashboardAttentionCount, rows.length),
                  style: DashboardCard.noteStyle,
                ),
              ],
            ),
          ),
          for (final (i, row) in rows.indexed) ...[
            if (i > 0) const Divider(height: 1, color: JitanColors.inputBorder),
            InkWell(
              hoverColor: JitanColors.tableHover,
              onTap: () => context.go(row.path),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 18),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            row.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: JitanTextStyles.tableCell.copyWith(fontWeight: FontWeight.w500),
                          ),
                          if (row.note case final note?) ...[
                            const SizedBox(height: 3),
                            Text(note, maxLines: 2, overflow: TextOverflow.ellipsis, style: DashboardCard.noteStyle),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 16),
                    Text(row.value, style: row.valueStyle),
                    const SizedBox(width: 12),
                    const Icon(Icons.chevron_right, size: 18, color: JitanColors.disabledText),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
