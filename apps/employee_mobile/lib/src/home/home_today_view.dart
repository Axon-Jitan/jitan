import 'package:flutter/material.dart';
import 'package:jitan_core/jitan_core.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../activity/activity_controller.dart';
import '../geofencing/workplace_presence.dart';
import '../l10n/employee_text_keys.dart';
import '../today/registration_failure_text.dart';
import '../today/time_entry_screen.dart';
import '../today/today_controller.dart';
import '../today/today_text.dart';
import '../widgets/phone_widgets.dart';
import '../widgets/tablet_frame.dart';
import 'early_finish.dart';
import 'finish_early_sheet.dart';
import 'home_clock.dart';
import 'home_day_pane.dart';
import 'home_day_split.dart';
import 'home_mode.dart';
import 'home_page.dart';
import 'home_project_row.dart';
import 'home_text.dart';
import 'home_week.dart';

/// Every state of Home (Figma `1836:2`): loading, couldn't load, the first
/// day, not started, working, away, "What happened?" and the day done. One
/// clock in every state of the day: the hands at now, the planned day on its
/// rim, and what the day came to in the line under it. The main button
/// follows how the employee registers ([HomeMode]).
class HomeTodayView extends StatelessWidget {
  const HomeTodayView({
    super.key,
    required this.today,
    required this.activity,
    required this.mode,
    required this.firstName,
    this.birthday,
    required this.navBar,
    required this.onCorrect,
    required this.onShowQr,
    required this.onSwitch,
    required this.onStartAgain,
    required this.onAnswerWithTime,
    this.week,
    this.onOpenWeek,
    required this.onOpenDay,
  });

  final TodayController today;
  final ActivityController activity;

  /// `null` while the phone's method is read.
  final HomeMode? mode;
  final String? firstName;

  /// Their own birthday, for the greeting on the day.
  final Birthday? birthday;
  final Widget navBar;

  /// "Forgot to start?" / "Finished earlier?": a time with a reason.
  final void Function(MyDay day, RegistrationBoundary boundary) onCorrect;
  final VoidCallback onShowQr;

  /// The day done: choose a project and start again (Figma `1904:4`).
  final VoidCallback onStartAgain;
  final VoidCallback onSwitch;

  /// "Travelling for work" / "Other": the time and reason wait for HR.
  final void Function(MyDay day) onAnswerWithTime;

  /// This week, for the rings at the bottom; `null` until it loaded, or when
  /// it couldn't.
  final MyPeriod? week;

  /// Opens Period on the week.
  final VoidCallback? onOpenWeek;

  /// "See the whole day": Period on today.
  final VoidCallback onOpenDay;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([today, activity]),
    builder: (context, _) {
      final mode = this.mode;
      return switch (today.state) {
        TodayLoaded(:final day) when mode != null => _loaded(context, day, mode),
        TodayFailed() => _page(
          context,
          title: context.t(EmployeeTextKeys.todayLoadFailedTitle),
          subtitle: context.t(EmployeeTextKeys.todayCheckConnection),
          action: _button(context, EmployeeTextKeys.todayTryAgain, today.retry),
        ),
        _ => _page(context, children: const [HomeSkeleton()]),
      };
    },
  );

  Widget _loaded(BuildContext context, MyDay day, HomeMode mode) => switch (TodayController.phaseOf(day)) {
    TodayPhase.firstDay => TimeEntryScreen(
      key: const ValueKey('first-day'),
      boundary: RegistrationBoundary.start,
      entry: RegistrationEntry.firstDay,
      scheduled: day.scheduledStart,
      planned: HomeClock.plannedArcs(
        start: HomeClock.minutesOf(day.scheduledStart),
        finish: HomeClock.minutesOf(day.scheduledFinish),
        pause: HomeClock.minutesOf(day.breakStart),
        resume: HomeClock.minutesOf(day.breakFinish),
      ),
      now: today.now,
      onConfirm: (hour, minute, _) => today.registerAt(RegistrationBoundary.start, RegistrationEntry.firstDay, hour, minute),
      bottomBar: navBar,
    ),
    TodayPhase.notStarted => _notStarted(context, day, mode),
    TodayPhase.working => switch (today.away) {
      final away? when today.needsAnswer => _question(context, day, away),
      final away? => _away(context, day, away),
      null => _working(context, day, mode),
    },
    TodayPhase.complete => switch (today.away) {
      final away? when away.onBreak => _away(context, day, away),
      _ => _complete(context, day),
    },
  };

  Widget _page(
    BuildContext context, {
    String? title,
    String? subtitle,
    InlineSpan? subtitleSpan,
    List<Widget> children = const [],
    Widget? action,
    Widget? link,
  }) =>
      HomePage(
        navBar: navBar,
        onRefresh: today.load,
        title: title,
        subtitle: subtitle,
        subtitleSpan: subtitleSpan,
        notice: today.refreshFailed && today.state is TodayLoaded
            ? PhoneRetryLine(
                message: context.t(EmployeeTextKeys.todayRefreshFailed),
                action: context.t(EmployeeTextKeys.todayTryAgain),
                onPressed: today.load,
              )
            : null,
        note: _saveFailure(context),
        action: action,
        link: link,
        side: _side(context),
        children: children,
      );

  /// On a tablet, today's timeline beside Home (Figma `1919:82`); held
  /// sideways, This week goes there too.
  Widget? _side(BuildContext context) {
    final state = today.state;
    if (!TabletFrame.isTablet(context) || state is! TodayLoaded) return null;
    return HomeDayPane(
      day: state.day,
      activities: activity.activity.today,
      now: today.now(),
      week: TabletFrame.hasRail(context) ? _weekOf(state.day) : null,
    );
  }

  /// "of 8h 00m".
  static String? _ofPlanned(BuildContext context, MyDay day) => switch (HomeText.plannedMinutes(day)) {
    final planned? when planned > 0 => context.t(EmployeeTextKeys.todayDayOf, args: {'time': TodayText.duration(context, planned)}),
    _ => null,
  };

  /// "You're working,\nDisan." with their name, the plain title without.
  String _named(BuildContext context, String named, String plain) => switch (firstName?.trim()) {
    final name? when name.isNotEmpty => context.t(named, args: {'name': name}),
    _ => context.t(plain),
  };

  /// The clock with its line under it.
  Widget _dayClock(MyDay day, HomeClockLine line) => Column(
    spacing: 16,
    children: [
      HomeClock(
        now: today.now(),
        plannedStart: day.scheduledStart,
        plannedFinish: day.scheduledFinish,
        breakStart: day.breakStart,
        breakFinish: day.breakFinish,
      ),
      line,
    ],
  );

  /// "**4h 18m** of 8h 00m · 30 min break": the total, then what goes with
  /// it. Travel is never here: it is on its Transport line in Period (D46).
  static HomeClockLine _totalLine(String total, String? ofPlanned, List<String?> more) {
    final rest = [?ofPlanned, ...more.nonNulls];
    if (rest.isEmpty) return HomeClockLine(strong: total);
    // "of 8h 00m" reads on from the total; anything else stands apart.
    return HomeClockLine(strong: total, rest: '${ofPlanned == null ? ' · ' : ' '}${rest.join(' · ')}');
  }

  /// This week at the bottom, once it loaded; beside Home on a tablet held
  /// sideways.
  List<Widget> _week(BuildContext context, MyDay day) => switch (_weekOf(day)) {
    final week? when !TabletFrame.hasRail(context) => [const SizedBox(height: 24), week],
    _ => const [],
  };

  Widget? _weekOf(MyDay day) => switch ((week, onOpenWeek)) {
    (final week?, final open?) => HomeWeek(week: week, today: day.date, onOpen: open),
    _ => null,
  };

  /// How the day's work splits, when there are two or more kinds.
  List<Widget> _split() {
    final breakdown = activity.activity.breakdown;
    if (!activity.activity.enabled || !HomeDaySplit.shows(breakdown)) return const [];
    return [const SizedBox(height: 24), HomeDaySplit(breakdown: breakdown, onOpenDay: onOpenDay)];
  }

  Widget? _saveFailure(BuildContext context) {
    final failure = today.registerFailure;
    final state = today.state;
    if (failure == null || state is! TodayLoaded) return null;
    final finishing = TodayController.phaseOf(state.day) == TodayPhase.working;
    return PhoneErrorNote(
      title: context.t(finishing ? EmployeeTextKeys.todaySaveFinishFailed : EmployeeTextKeys.todaySaveStartFailed),
      message: context.t(registrationFailureKey(failure)),
    );
  }

  Widget _button(BuildContext context, String key, VoidCallback onPressed) =>
      JitanMobileButton(label: context.t(key), size: JitanMobileButtonSize.phone, busy: today.busy, onPressed: onPressed);

  Widget _link(BuildContext context, String key, VoidCallback onPressed) =>
      PhoneQuietLink(label: context.t(key), onPressed: today.busy ? null : onPressed);

  Widget _notStarted(BuildContext context, MyDay day, HomeMode mode) {
    void startNow() => today.registerNow(RegistrationBoundary.start);
    return _page(
      context,
      title: TodayText.greeting(context, firstName, today.now(), birthday: birthday),
      subtitle: context.t(switch (mode) {
        HomeMode.automatic => EmployeeTextKeys.todayNotStartedAutomatic,
        HomeMode.qr => EmployeeTextKeys.todayNotStartedQr,
        HomeMode.manual => EmployeeTextKeys.todayNotStartedText,
      }),
      children: [
        _dayClock(day, HomeClockLine(rest: HomeText.plannedSpan(context, day))),
        ..._week(context, day),
      ],
      action: switch (mode) {
        HomeMode.automatic => null,
        HomeMode.qr => _button(context, EmployeeTextKeys.todayShowQr, onShowQr),
        HomeMode.manual => _button(context, EmployeeTextKeys.todayStartWork, startNow),
      },
      link: switch (mode) {
        HomeMode.automatic => _link(context, EmployeeTextKeys.todayStartNow, startNow),
        HomeMode.qr => _link(context, EmployeeTextKeys.todayStartInApp, startNow),
        HomeMode.manual => _link(context, EmployeeTextKeys.todayForgotStart, () => onCorrect(day, RegistrationBoundary.start)),
      },
    );
  }

  Widget _working(BuildContext context, MyDay day, HomeMode mode) {
    final start = shownTime(day.day, RegistrationBoundary.start);
    final elapsed = start.at == null ? null : RunningTotal.ofToday(day, start.at!, activity.activity.current, today.now());
    // Well before the planned finish, the phone asks first (EarlyFinish).
    Future<void> finishNow() async {
      final now = today.now();
      if (EarlyFinish.asks(day, now)) {
        final sure = await askToFinishEarly(
          context,
          at: _clock(now),
          plannedFinish: day.scheduledFinish,
          worked: elapsed == null ? null : TodayText.duration(context, elapsed),
        );
        if (!sure) return;
      }
      await today.registerNow(RegistrationBoundary.finish);
    }

    return _page(
      context,
      title: _named(context, EmployeeTextKeys.todayWorkingTitleNamed, EmployeeTextKeys.todayWorkingTitle),
      subtitle: HomeText.since(context, day),
      children: [
        _dayClock(
          day,
          _totalLine(elapsed == null ? '--' : TodayText.duration(context, elapsed), _ofPlanned(context, day), const []),
        ),
        if (activity.showsCard) ...[const SizedBox(height: 24), HomeProjectRow(activity: activity.activity.current, onSwitch: onSwitch)],
        ..._split(),
      ],
      action: switch (mode) {
        HomeMode.automatic => null,
        HomeMode.qr => _button(context, EmployeeTextKeys.todayShowQr, onShowQr),
        HomeMode.manual => _button(context, EmployeeTextKeys.todayFinishWork, finishNow),
      },
      link: switch (mode) {
        HomeMode.automatic => _link(context, EmployeeTextKeys.todayFinishNow, finishNow),
        HomeMode.qr => _link(context, EmployeeTextKeys.todayFinishInApp, finishNow),
        HomeMode.manual => _link(context, EmployeeTextKeys.todayFinishedEarlier, () => onCorrect(day, RegistrationBoundary.finish)),
      },
    );
  }

  static String _clock(DateTime at) {
    final local = at.toLocal();
    return '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
  }

  /// Registers nothing: the day just keeps running (D32).
  Widget _away(BuildContext context, MyDay day, AwayFromWorkplace away) {
    final minutes = today.now().difference(away.leftAt).inMinutes.clamp(0, 24 * 60);
    final time = _clock(away.leftAt);
    return _page(
      context,
      title: context.t(EmployeeTextKeys.todayAwayTitle),
      subtitle: away.name == null
          ? context.t(EmployeeTextKeys.todayAwayTextNoName, args: {'time': time})
          : context.t(EmployeeTextKeys.todayAwayText, args: {'place': away.name!, 'time': time}),
      children: [
        _dayClock(
          day,
          HomeClockLine(
            strong: context.t(EmployeeTextKeys.todayAwayMinutes, args: {'minutes': minutes}),
            rest: ' · ${context.t(EmployeeTextKeys.todayAwayNoAction)}',
          ),
        ),
        const SizedBox(height: 24),
        Text(context.t(EmployeeTextKeys.todayAwayKeepText), textAlign: TextAlign.center, style: JitanMobileTextStyles.detail),
      ],
    );
  }

  /// An hour after leaving (D34). Says "the time you left": the rounded
  /// time is the server's to work out (rule §6).
  Widget _question(BuildContext context, MyDay day, AwayFromWorkplace away) {
    final time = _clock(away.leftAt);
    PhoneListRow answer(String key, VoidCallback onTap) => PhoneListRow(
      title: context.t(key),
      titleStyle: JitanMobileTextStyles.rowText.copyWith(fontWeight: FontWeight.w500),
      trailing: const PhoneChevron(),
      onTap: today.busy ? null : onTap,
    );
    // Not answered the day before: it says so (geofencing review, 2026-12-22).
    final yesterday = !TodayController.isSameDay(away.leftAt, today.now());
    return _page(
      context,
      title: context.t(EmployeeTextKeys.todayAnswerTitle),
      subtitle: switch ((away.name, yesterday)) {
        (null, false) => context.t(EmployeeTextKeys.todayAnswerTextNoName, args: {'time': time}),
        (null, true) => context.t(EmployeeTextKeys.todayAnswerTextNoNameYesterday, args: {'time': time}),
        (final name?, false) => context.t(EmployeeTextKeys.todayAnswerText, args: {'place': name, 'time': time}),
        (final name?, true) => context.t(EmployeeTextKeys.todayAnswerTextYesterday, args: {'place': name, 'time': time}),
      },
      children: [
        PhoneListCard(
          padding: EdgeInsets.zero,
          children: [
            answer(EmployeeTextKeys.todayAnswerFinished, today.answerFinished),
            answer(EmployeeTextKeys.todayAnswerBreak, today.answerBreak),
            answer(EmployeeTextKeys.todayAnswerTravelling, () => onAnswerWithTime(day)),
            answer(EmployeeTextKeys.todayAnswerOther, () => onAnswerWithTime(day)),
          ],
        ),
        const SizedBox(height: 14),
        Text(context.t(EmployeeTextKeys.todayAnswerNote), style: JitanMobileTextStyles.detail),
      ],
    );
  }

  Widget _complete(BuildContext context, MyDay day) {
    final waiting = day.day?.pending.isNotEmpty ?? false;
    final minutes = day.registeredMinutes;
    final breakMinutes = day.breakMinutes ?? 0;
    return _page(
      context,
      title: _named(context, EmployeeTextKeys.todayCompleteTitleNamed, EmployeeTextKeys.todayCompleteTitle),
      subtitleSpan: HomeText.daySpan(day.day),
      children: [
        _dayClock(
          day,
          waiting || minutes == null
              ? HomeClockLine(
                  strong: context.t(EmployeeTextKeys.todayWaitingForHr),
                  rest: '\n${context.t(EmployeeTextKeys.todayCompleteWaitingTotal)}',
                )
              : _totalLine(TodayText.duration(context, minutes), _ofPlanned(context, day), [
                  if (breakMinutes > 0 && BreakRule.takenOff(day.day)) context.t(EmployeeTextKeys.todayBreak, args: {'minutes': breakMinutes}),
                ]),
        ),
        ..._split(),
        // The last project: the way back to work (Figma `1904:4`).
        if (activity.showsCard) ...[
          const SizedBox(height: 24),
          HomeProjectRow(
            activity: activity.activity.current,
            onSwitch: onStartAgain,
            until: shownTime(day.day, RegistrationBoundary.finish).local,
          ),
        ],
        ..._week(context, day),
      ],
    );
  }
}
