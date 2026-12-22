import 'package:flutter/material.dart';
import 'package:jitan_api_client/jitan_api_client.dart';
import 'package:jitan_core/jitan_core.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../home/home_page.dart';
import '../home/home_text.dart';
import '../l10n/employee_text_keys.dart';
import '../today/today_controller.dart';
import '../today/today_text.dart';
import '../widgets/day_split_bar.dart';
import '../widgets/tablet_frame.dart';
import '../widgets/week_rings.dart';
import 'day_details_screen.dart';
import 'day_total.dart';
import 'period_controller.dart';
import 'period_month.dart';
import 'period_nothing_yet.dart';
import 'period_stamps.dart';
import 'period_text.dart';
import 'period_widgets.dart';

/// "Period" (Figma `1595:577`, 2026-11-13): the employee's own registered
/// time, from the server, in Home's calm style: a Day | Week | Month switch,
/// the total and the day's timeline with its stamps (registrations, what
/// the day went on, the break).
class PeriodScreen extends StatefulWidget {
  const PeriodScreen({
    super.key,
    required this.api,
    required this.onSessionEnded,
    this.clock,
    this.bottomBar,
    this.current,
    this.activities = const [],
    this.breakdown,
    this.initialView = PeriodView.day,
  });

  final TimeRegistrationsApi api;
  final VoidCallback onSessionEnded;
  final DateTime Function()? clock;
  final Widget? bottomBar;

  /// What the employee is on, so the total here is the one on Home (D39).
  final CurrentActivity? current;

  /// Today's activities, as Home already has them.
  final List<ActivityEntry> activities;

  /// How today's time splits, as Home already has it.
  final ActivityBreakdown? breakdown;

  /// Week when opened from Home's "This week".
  final PeriodView initialView;

  @override
  State<PeriodScreen> createState() => _PeriodScreenState();
}

class _PeriodScreenState extends State<PeriodScreen> {
  late final _controller = PeriodController(
    widget.api,
    onSessionEnded: widget.onSessionEnded,
    clock: widget.clock,
    view: widget.initialView,
  )..load();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// The day beside the week or month on a tablet held sideways; today
  /// until another is chosen.
  DateTime? _chosen;

  Future<void> _open(DateTime date) async {
    if (TabletFrame.hasRail(context)) {
      setState(() => _chosen = date);
      return;
    }
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => DayDetailsScreen(
          api: widget.api,
          date: date,
          today: _controller.today,
          now: _controller.now,
          onSessionEnded: widget.onSessionEnded,
          bottomBar: widget.bottomBar,
        ),
      ),
    );
    if (changed == true && mounted) await _controller.load();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _controller,
    builder: (context, _) {
      final navBar = widget.bottomBar ?? const SizedBox.shrink();
      if (_controller.state is PeriodFailed) {
        return HomePage(
          navBar: navBar,
          onRefresh: _controller.load,
          title: context.t(EmployeeTextKeys.periodFailedTitle),
          subtitle: context.t(EmployeeTextKeys.todayCheckConnection),
          action: JitanMobileButton(
            label: context.t(EmployeeTextKeys.todayTryAgain),
            size: JitanMobileButtonSize.phone,
            onPressed: _controller.load,
          ),
        );
      }
      final (from, to) = _controller.range;
      final nothingYet = switch (_controller.state) {
        PeriodDayLoaded(:final today) when _nothingYet(today) => today,
        _ => null,
      };
      return HomePage(
        navBar: navBar,
        onRefresh: _controller.load,
        side: _side(context),
        sideScrolls: false,
        title: context.t(EmployeeTextKeys.periodTitle),
        subtitle: switch (_controller.view) {
          PeriodView.day => PeriodText.dayMonth(context, from),
          PeriodView.week => PeriodText.range(context, from, to),
          PeriodView.month => PeriodText.month(context, from),
        },
        fill: nothingYet == null ? null : PeriodNothingYet(today: nothingYet),
        children: [
          PeriodViewSwitch(view: _controller.view, onSelected: _controller.select),
          const SizedBox(height: 24),
          ...switch (_controller.state) {
            PeriodDayLoaded() when nothingYet != null => const <Widget>[],
            PeriodDayLoaded(:final today) => _day(context, today),
            PeriodRangeLoaded(:final period) => _controller.view == PeriodView.week ? _week(context, period) : _month(context, period),
            _ => const [PeriodSkeleton()],
          },
        ],
      );
    },
  );

  /// Beside the week or the month on a tablet held sideways (Figma
  /// `1920:2`): the chosen day, as its own page shows it. The day view
  /// stands alone.
  Widget? _side(BuildContext context) {
    if (!TabletFrame.hasRail(context) || _controller.view == PeriodView.day) return null;
    final date = _chosen ?? _controller.today;
    return DayDetailsScreen(
      key: ValueKey(date),
      api: widget.api,
      date: date,
      today: _controller.today,
      now: _controller.now,
      onSessionEnded: widget.onSessionEnded,
      embedded: true,
      onChanged: _controller.load,
    );
  }

  /// Nothing registered today and not working (Figma `1900:214`): the
  /// empty clock fills the room instead of a 0h 00m and one line.
  static bool _nothingYet(MyDay today) => today.day == null && TodayController.phaseOf(today) != TodayPhase.working;

  /// This day (Figma `1854:4`): the total on the page, how it splits, and
  /// today's timeline.
  List<Widget> _day(BuildContext context, MyDay today) {
    final day = today.day;
    final start =
        day?.start?.rounded ??
        day?.start?.actual ??
        switch (day?.pending.where((p) => p.boundary == RegistrationBoundary.start).firstOrNull) {
          final p? => p.rounded ?? p.requested,
          null => null,
        };
    // Running exactly when Home says so, a start waiting for HR included
    // (D39: the total here is the one on Home).
    final working = TodayController.phaseOf(today) == TodayPhase.working;
    final now = _controller.now();
    final minutes =
        today.registeredMinutes ??
        (day == null ? 0 : null) ??
        (working && start != null ? RunningTotal.ofToday(today, start, widget.current, now) : null);
    final line = working
        ? context.t(EmployeeTextKeys.periodWorkingSince, args: {'time': shownTime(day, RegistrationBoundary.start).local ?? '--:--'})
        : today.registeredMinutes != null
        ? HomeText.plannedLine(context, today)
        : day == null
        ? null
        : PeriodText.dayLine(context, MyPeriodDay(date: today.date, day: day)).$1;
    final stamps = PeriodStamps.of(
      context,
      day: day,
      activities: widget.activities,
      breakStart: today.breakStart,
      breakMinutes: today.breakMinutes,
      now: '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}',
    );
    final split = widget.breakdown;
    return [
      DayTotal(
        label: context.t(EmployeeTextKeys.todayWorkingRegistered),
        value: minutes == null ? context.t(EmployeeTextKeys.periodNotCounted) : TodayText.duration(context, minutes),
        smallValue: minutes == null,
        line: line,
      ),
      if (split != null && DaySplitBar.shows(split)) ...[const SizedBox(height: 16), DaySplitBar(breakdown: split)],
      const SizedBox(height: 24),
      if (stamps.isEmpty)
        Text(context.t(EmployeeTextKeys.periodNothingToday), style: JitanMobileTextStyles.pageSubtitle)
      else
        PeriodTimeline(stamps: stamps),
    ];
  }

  /// This week (Figma `1857:2`): the total on the page, Home's ring per day
  /// and the days.
  List<Widget> _week(BuildContext context, MyPeriod period) => [
    DayTotal(
      label: context.t(EmployeeTextKeys.periodWeekRegistered),
      value: PeriodText.duration(context, period.registeredMinutes),
      line: period.plannedMinutes > 0
          ? context.t(EmployeeTextKeys.periodWeekPlanned, args: {'hours': PeriodText.hours(context, period.plannedMinutes)})
          : null,
    ),
    const SizedBox(height: 24),
    WeekRings(days: period.days, today: _controller.today),
    const SizedBox(height: 24),
    PeriodDayList(
      days: [
        for (final d in period.days)
          if (!d.date.isAfter(_controller.today)) d,
      ],
      onOpen: (d) => _open(d.date),
    ),
  ];

  /// This month (Figma `1869:2`): the total with how far the month is, the
  /// calendar, and a row per day that needs the employee.
  List<Widget> _month(BuildContext context, MyPeriod period) => [
    DayTotal(
      label: context.t(EmployeeTextKeys.periodMonthRegisteredThis),
      value: PeriodText.duration(context, period.registeredMinutes),
      progress: period.plannedMinutes > 0 ? period.registeredMinutes / period.plannedMinutes : null,
      line: context.t(EmployeeTextKeys.periodMonthOfPlanned, args: {'hours': PeriodText.hours(context, period.plannedMinutes)}),
    ),
    const SizedBox(height: 24),
    PeriodMonthCalendar(
      days: period.days,
      today: _controller.today,
      onOpen: (d) {
        if (!d.date.isAfter(_controller.today)) _open(d.date);
      },
    ),
    if (PeriodNeedsYou.of(period.days).isNotEmpty) ...[
      const SizedBox(height: 24),
      PeriodNeedsYou(days: period.days, onOpen: (d) => _open(d.date)),
    ],
  ];
}
