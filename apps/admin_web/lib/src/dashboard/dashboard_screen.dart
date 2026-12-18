import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:jitan_api_client/jitan_api_client.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../app/admin_routes.dart';
import '../groups/group_state_text.dart';
import '../time_records/time_record_status_filter.dart';
import '../l10n/admin_text_keys.dart';
import '../reports/reports_controller.dart';
import 'dashboard_attention.dart';
import 'dashboard_birthdays.dart';
import 'dashboard_card_choice.dart';
import 'dashboard_changes_card.dart';
import 'dashboard_company_card.dart';
import 'dashboard_controller.dart';
import 'dashboard_customise_panel.dart';
import 'dashboard_over_under_card.dart';
import 'dashboard_projects_card.dart';
import 'dashboard_right_now.dart';
import 'dashboard_ring.dart';
import 'dashboard_shares_card.dart';
import 'dashboard_timeline_card.dart';
import 'dashboard_where_card.dart';
import 'dashboard_worked_chart.dart';
import '../period/chosen_period.dart';
import '../period/period_button.dart';
import '../period/period_text.dart';
import 'dashboard_text.dart';

/// HR/Admin Dashboard (Figma V11 `1799:2`), in three levels. Today, live:
/// Right now, the day's timeline with its filters, and what needs HR beside
/// the week's birthdays. The period, its picker on its heading: Worked vs
/// planned across the width, Over and under plan beside By group, Hours by
/// project beside where hours were worked. The company as it is now: around
/// the company beside the recent changes by HR and Admin. A card with a
/// chevron stays folded in this browser; a card with nothing in it is left
/// out and its neighbour takes the width (product owner, 2026-12-17). Only
/// what Jitan can calculate, and every number from the server. Customise
/// switches cards off in this browser (Figma `1801:2`); Right now stays.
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

  /// From this width two cards sit side by side.
  static const _middleAcrossFrom = 900.0;
  static const _sideWidth = 400.0;

  /// The cards this browser folded, each under `jitan.dashboard.folded.<card>`.
  static const _foldedKey = 'jitan.dashboard.folded.';
  static const _timeline = 'timeline', _overUnder = 'overUnder', _projects = 'projects';
  late final _folded = {
    for (final card in const [_timeline, _overUnder, _projects])
      if (widget.store.read('$_foldedKey$card') == 'true') card,
  };

  bool _isFolded(String card) => _folded.contains(card);

  /// The cards switched off in Customise, kept in this browser.
  late var _hidden = DashboardCardChoices.hiddenIn(widget.store);

  bool _shows(DashboardCardChoice card) => !_hidden.contains(card);

  void _customise() => showJitanSidePanel<void>(
    context,
    builder: (_) => DashboardCustomisePanel(
      hidden: _hidden,
      onChanged: (hidden) {
        DashboardCardChoices.save(widget.store, hidden);
        setState(() => _hidden = hidden);
      },
    ),
  );

  ValueChanged<bool> _fold(String card) => (folded) {
    setState(() => folded ? _folded.add(card) : _folded.remove(card));
    if (folded) {
      widget.store.write('$_foldedKey$card', 'true');
    } else {
      widget.store.delete('$_foldedKey$card');
    }
  };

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

  /// The period's last days so far, within what Time records shows at once.
  ({DateTime from, DateTime to}) _periodSoFar() {
    final period = _controller.period;
    final today = DateTime(_now.year, _now.month, _now.day);
    final to = period.to.isAfter(today) ? today : period.to;
    final earliest = DateTime(to.year, to.month, to.day - TimeRecordList.maxPeriodDays + 1);
    return (from: period.from.isBefore(earliest) ? earliest : period.from, to: to);
  }

  /// One project's report, for the Dashboard's period.
  void _openProject(int projectId) {
    ReportsController.rememberPeriod(widget.store, _controller.period);
    _open(AdminRoutes.reportsOfProject(projectId));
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
    top: Padding(
      padding: const EdgeInsets.only(bottom: _gap),
      child: JitanPageHeader(
        title: _greeting(context),
        subtitle: DashboardText.longDate(context, _now),
        action: TextButton(
          onPressed: _customise,
          style: TextButton.styleFrom(
            foregroundColor: JitanColors.ink,
            textStyle: JitanTextStyles.tableCell.copyWith(fontWeight: FontWeight.w500),
          ),
          child: Text(context.t(AdminTextKeys.dashboardCustomise)),
        ),
      ),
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
      final day = DateTime(_now.year, _now.month, _now.day);

      final wide = constraints.maxWidth >= _middleAcrossFrom;
      final phone = constraints.maxWidth < JitanDimensions.phoneBreakpoint;

      final attention = _shows(DashboardCardChoice.needs) && DashboardAttention.hasAny(dashboard)
          ? DashboardAttention(dashboard: dashboard, period: _controller.period, today: _now)
          : null;
      final birthdays = !_shows(DashboardCardChoice.birthdays) || dashboard.birthdays.isEmpty
          ? null
          : DashboardBirthdays(birthdays: dashboard.birthdays, today: _now);
      final overUnder = !_shows(DashboardCardChoice.overUnder) || dashboard.overUnder.isEmpty
          ? null
          : DashboardOverUnderCard(
              people: dashboard.overUnder,
              folded: _isFolded(_overUnder),
              onFold: _fold(_overUnder),
              onOpenPerson: (code) {
                final days = _periodSoFar();
                _open(AdminRoutes.timeRecordsOf(from: days.from, to: days.to, search: code));
              },
            );
      final shares = _shows(DashboardCardChoice.shares) && DashboardSharesCard.hasAny(dashboard)
          ? DashboardSharesCard(groups: dashboard.groups, companies: dashboard.companies)
          : null;
      final projects = !_shows(DashboardCardChoice.projects) || dashboard.projects.isEmpty
          ? null
          : DashboardProjectsCard(
              projects: dashboard.projects,
              folded: _isFolded(_projects),
              onFold: _fold(_projects),
              onOpenProject: _openProject,
            );
      final where = !_shows(DashboardCardChoice.where) || DashboardWhereCard.splitOf(dashboard) == null
          ? null
          : DashboardWhereCard(dashboard: dashboard);
      final worked = _shows(DashboardCardChoice.worked)
          ? DashboardWorkedChart(
              dashboard: dashboard,
              fill: false,
              onOpen: (bucket) => _open(AdminRoutes.timeRecordsOf(from: bucket.from, to: _lastOf(bucket.from, bucket.to))),
            )
          : null;
      final company = _shows(DashboardCardChoice.company) ? DashboardCompanyCard(dashboard: dashboard, now: _now) : null;
      final changes = !_shows(DashboardCardChoice.changes) || DashboardChangesCard.known(dashboard.changes).isEmpty
          ? null
          : DashboardChangesCard(changes: dashboard.changes, now: _now);

      /// [main] beside [side] when wide, each ending at its last row.
      List<Widget> pair(Widget? main, Widget? side) => [
        if (main != null && side != null && wide)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: _gap,
            children: [
              Expanded(child: main),
              SizedBox(width: _sideWidth, child: side),
            ],
          )
        else ...[?main, ?side],
      ];

      return Padding(
        // Room for the cards' shadows above the page's end.
        padding: const EdgeInsets.only(bottom: 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: _gap,
          children: [
            // Today: live, whatever the period.
            _Section(
              title: context.t(AdminTextKeys.dashboardTodaySection),
              note: context.t(AdminTextKeys.dashboardTodayLive, args: {'time': DashboardText.clock(_now)}),
              stacked: phone,
              first: true,
            ),
            DashboardRightNow(
              dashboard: dashboard,
              now: _now,
              ringParts: _ringParts(context, dashboard),
              onOpenToday: () => _open(AdminRoutes.timeRecordsOf(from: day, to: day)),
              // Their day in Time records, where HR fixes and approves.
              onOpenPerson: (code) => _open(AdminRoutes.timeRecordsOf(from: day, to: day, search: code)),
            ),
            if (dashboard.people.isNotEmpty && _shows(DashboardCardChoice.timeline))
              DashboardTimelineCard(
                people: dashboard.people,
                now: _now,
                folded: _isFolded(_timeline),
                onFold: _fold(_timeline),
                onOpenPerson: (code) => _open(AdminRoutes.timeRecordsOf(from: day, to: day, search: code)),
              ),
            ...pair(attention, birthdays),
            // The period's section: everything under its heading follows it;
            // no heading when every card under it is switched off.
            if ([worked, overUnder, shares, projects, where].any((card) => card != null))
              _Section(
                title: _periodName(context),
                note: context.t(AdminTextKeys.dashboardPeriodSectionNote),
                stacked: phone,
                action: PeriodButton(
                  period: _controller.period,
                  today: _now,
                  onChanged: _controller.updatePeriod,
                  expanded: phone,
                ),
              ),
            ?worked,
            ...pair(overUnder, shares),
            ...pair(projects, where),
            // The company as it is now, whatever the period.
            if (company != null || changes != null)
              _Section(
                title: context.t(AdminTextKeys.dashboardCompanySection),
                note: context.t(AdminTextKeys.dashboardCompanySectionNote),
                stacked: phone,
              ),
            ...pair(company, changes),
          ],
        ),
      );
    },
  );

  List<RingPart> _ringParts(BuildContext context, Dashboard dashboard) => [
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
      strength: 0.12,
      onOpen: _todayWith(const TimeRecordStatusFilter.only(TimeRecordStatus.notStarted)),
    ),
  ];
}

/// A heading over the cards that follow it, with what they follow at the
/// right (the period's picker); under it on a phone.
class _Section extends StatelessWidget {
  const _Section({required this.title, required this.note, required this.stacked, this.action, this.first = false});

  final String title;
  final String note;
  final bool stacked;
  final Widget? action;

  /// The page's first heading, right under the greeting: no room above.
  final bool first;

  @override
  Widget build(BuildContext context) {
    final heading = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          header: true,
          child: Text(title, style: JitanTextStyles.pageTitle.copyWith(fontSize: 20, height: 1.3)),
        ),
        const SizedBox(height: 2),
        Text(note, style: JitanTextStyles.tableCell.copyWith(color: JitanColors.inkMuted)),
      ],
    );
    return Padding(
      padding: EdgeInsets.only(top: first ? 0 : 16),
      child: switch (action) {
        null => heading,
        final Widget action when stacked => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [heading, const SizedBox(height: 12), action],
        ),
        final Widget action => Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(child: heading),
            const SizedBox(width: 16),
            action,
          ],
        ),
      },
    );
  }
}
