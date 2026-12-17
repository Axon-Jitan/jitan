import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:jitan_api_client/jitan_api_client.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../app/admin_routes.dart';
import '../groups/group_state_text.dart';
import '../time_records/time_record_status_filter.dart';
import '../l10n/admin_text_keys.dart';
import 'dashboard_attention.dart';
import 'dashboard_birthdays.dart';
import 'dashboard_card.dart';
import 'dashboard_controller.dart';
import 'dashboard_ring.dart';
import 'dashboard_hours_chart.dart';
import '../period/chosen_period.dart';
import '../period/period_button.dart';
import '../period/period_text.dart';
import '../reports/reports_controller.dart';
import 'dashboard_text.dart';
import 'dashboard_today.dart';

/// HR/Admin Dashboard (Figma `1646:2`, nothing to do `1650:2`, phone
/// `1650:199`): one card for right now and the period's hours, then what
/// needs HR and today's people. Only what Jitan can calculate, and every
/// number from the server. Today is always now; the hours and the days to
/// review follow the period.
class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key, required this.api, required this.store, this.firstName, this.today});

  final DashboardApi api;
  final SessionStore store;

  /// Who is signed in, for the greeting; a plain greeting without it.
  final String? firstName;

  /// `DateTime.now` when `null`.
  final DateTime Function()? today;

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  late final _now = (widget.today ?? DateTime.now)();
  late final _controller = DashboardController(widget.api, widget.store, today: _now)..load();

  static const _gap = 24.0;

  /// From this width the two lists sit side by side.
  static const _listsAcrossFrom = 900.0;
  static const _todayWidth = 430.0;

  /// From this width the hero's two halves sit side by side.
  static const _heroAcrossFrom = 820.0;
  static const _ringWidth = 360.0;

  /// The line between the hero's halves: as tall as the ring and its label.
  static const _heroRuleHeight = 182.0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _open(String location) => context.go(location);

  /// Today's Time records with [status].
  VoidCallback _todayWith(TimeRecordStatusFilter status) {
    final today = DateTime(_now.year, _now.month, _now.day);
    return () => _open(AdminRoutes.timeRecordsOf(status: status.wireName, from: today, to: today));
  }

  /// A bar's last day, within what Time records shows at once.
  static DateTime _lastOf(DateTime from, DateTime to) {
    final latest = DateTime(from.year, from.month, from.day + TimeRecordList.maxPeriodDays - 1);
    return to.isAfter(latest) ? latest : to;
  }

  /// "Good morning, Hanne", by the hour of the day.
  String _greeting(BuildContext context) {
    final name = widget.firstName?.trim() ?? '';
    final (named, plain) = switch (_now.hour) {
      < 12 => (AdminTextKeys.dashboardGreetingMorning, AdminTextKeys.dashboardGreetingMorningPlain),
      < 18 => (AdminTextKeys.dashboardGreetingAfternoon, AdminTextKeys.dashboardGreetingAfternoonPlain),
      _ => (AdminTextKeys.dashboardGreetingEvening, AdminTextKeys.dashboardGreetingEveningPlain),
    };
    return name.isEmpty ? context.t(plain) : context.t(named, args: {'name': name});
  }

  /// "last 7 days", or the days of a custom period.
  String _periodName(BuildContext context) {
    final period = _controller.period;
    return period.preset == PeriodPreset.custom
        ? PeriodText.range(context, period.from, period.to)
        : context.t(period.preset.labelKey);
  }

  @override
  Widget build(BuildContext context) => JitanListPage(
    top: ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        final phone = MediaQuery.sizeOf(context).width < JitanDimensions.phoneBreakpoint;
        return Padding(
          padding: const EdgeInsets.only(bottom: _gap),
          child: JitanPageHeader(
            title: _greeting(context),
            subtitle: DashboardText.longDate(context, _now),
            action: PeriodButton(
              period: _controller.period,
              today: _now,
              onChanged: _controller.updatePeriod,
              expanded: phone,
            ),
          ),
        );
      },
    ),
    list: [
      ListenableBuilder(
        listenable: _controller,
        builder: (context, _) => SliverToBoxAdapter(
          child: switch (_controller.state) {
            DashboardLoading() => GroupStateText(context.t(AdminTextKeys.dashboardLoading)),
            DashboardFailed() => GroupStateText(
              context.t(AdminTextKeys.dashboardLoadFailed),
              onRetry: _controller.load,
            ),
            DashboardLoaded(:final dashboard) => _content(context, dashboard),
          },
        ),
      ),
    ],
  );

  Widget _content(BuildContext context, Dashboard dashboard) => LayoutBuilder(
    builder: (context, constraints) {
      final attention = DashboardAttention(dashboard: dashboard, period: _controller.period, today: _now);
      final day = DateTime(_now.year, _now.month, _now.day);
      final ofPeriod = dashboard.periodPeople != null;
      final across = constraints.maxWidth >= _listsAcrossFrom;
      final birthdays = dashboard.birthdays.isEmpty
          ? null
          : DashboardBirthdays(birthdays: dashboard.birthdays, today: _now);
      final today = DashboardToday(
        fill: across,
        title: ofPeriod ? _periodName(context) : context.t(AdminTextKeys.dashboardToday),
        people: dashboard.people,
        periodPeople: dashboard.periodPeople,
        // Their days in Time records, where HR fixes and approves.
        onOpen: (code) {
          final period = _controller.period;
          _open(
            ofPeriod
                ? AdminRoutes.timeRecordsOf(from: period.from, to: period.to, search: code)
                : AdminRoutes.timeRecordsOf(from: day, to: day, search: code),
          );
        },
        onSeeEveryone: () {
          if (ofPeriod) {
            ReportsController.rememberPeriod(widget.store, _controller.period);
            _open(AdminRoutes.reports);
          } else {
            _open(AdminRoutes.timeRecordsOf(from: day, to: day));
          }
        },
      );
      return Padding(
        // Room for the cards' shadows above the page's end.
        padding: const EdgeInsets.only(bottom: 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: _gap,
          children: [
            _hero(context, dashboard),
            // The left column sets the height; Today is as tall and holds
            // as many people as fit, so the bottoms line up (product owner,
            // 2026-12-17). Its last card grows if Today needs more.
            if (across)
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: _gap,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        spacing: _gap,
                        children: [
                          if (birthdays == null) Expanded(child: attention) else ...[attention, Expanded(child: birthdays)],
                        ],
                      ),
                    ),
                    SizedBox(width: _todayWidth, child: today),
                  ],
                ),
              )
            else ...[
              attention,
              ?birthdays,
              today,
            ],
          ],
        ),
      );
    },
  );

  /// Right now and the period's hours, in one card.
  Widget _hero(BuildContext context, Dashboard dashboard) => DashboardCard(
    child: LayoutBuilder(
      builder: (context, constraints) {
        final across = constraints.maxWidth >= _heroAcrossFrom;
        final pad = across ? 40.0 : 24.0;
        final now = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Semantics(
              header: true,
              child: Text(context.t(AdminTextKeys.dashboardRightNow).toUpperCase(), style: DashboardCard.labelStyle),
            ),
            const SizedBox(height: 20),
            _ring(context, dashboard),
          ],
        );
        final hours = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            DashboardHoursHeading(
              label: context.t(AdminTextKeys.dashboardHoursHeading, args: {'period': _periodName(context)}),
              dashboard: dashboard,
            ),
            const SizedBox(height: 14),
            DashboardHoursChart(
              buckets: dashboard.buckets,
              size: dashboard.bucketSize,
              today: _now,
              onOpen: (bucket) =>
                  _open(AdminRoutes.timeRecordsOf(from: bucket.from, to: _lastOf(bucket.from, bucket.to))),
            ),
          ],
        );
        if (!across) {
          return Padding(
            padding: EdgeInsets.all(pad),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                now,
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Divider(height: 1, color: JitanColors.inputBorder),
                ),
                hours,
              ],
            ),
          );
        }
        return Padding(
          padding: EdgeInsets.symmetric(horizontal: pad, vertical: 36),
          // No IntrinsicHeight here: the ring and the chart lay themselves
          // out by the width they get.
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(width: _ringWidth, child: now),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 44),
                child: SizedBox(
                  height: _heroRuleHeight,
                  child: VerticalDivider(width: 1, color: JitanColors.inputBorder),
                ),
              ),
              Expanded(child: hours),
            ],
          ),
        );
      },
    ),
  );

  Widget _ring(BuildContext context, Dashboard dashboard) => DashboardRing(
    caption: context.t(AdminTextKeys.dashboardRingCaption),
    heading: context.t(AdminTextKeys.dashboardOfScheduled, args: {'count': DashboardText.number(dashboard.scheduled)}),
    parts: [
      (
        label: context.t(AdminTextKeys.dashboardRingWorking),
        value: dashboard.working,
        strength: 1,
        onOpen: _todayWith(TimeRecordStatusFilter.only(TimeRecordStatus.working)),
      ),
      (
        label: context.t(AdminTextKeys.dashboardRingFinished),
        value: dashboard.finished,
        strength: 0.4,
        onOpen: _todayWith(TimeRecordStatusFilter.finished),
      ),
      (
        label: context.t(AdminTextKeys.dashboardRingNotStarted),
        value: dashboard.notStarted,
        strength: 0.1,
        onOpen: _todayWith(const TimeRecordStatusFilter.only(TimeRecordStatus.notStarted)),
      ),
    ],
  );
}
