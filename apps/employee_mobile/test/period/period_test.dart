import 'package:employee_mobile/src/app/employee_app.dart';
import 'package:employee_mobile/src/period/day_clock.dart';
import 'package:employee_mobile/src/period/day_total.dart';
import 'package:employee_mobile/src/period/period_month.dart';
import 'package:employee_mobile/src/period/period_nothing_yet.dart';
import 'package:employee_mobile/src/period/period_widgets.dart';
import 'package:employee_mobile/src/today/entry_clock.dart';
import 'package:employee_mobile/src/widgets/day_split_bar.dart';
import 'package:employee_mobile/src/widgets/phone_widgets.dart';
import 'package:employee_mobile/src/widgets/week_rings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../support/fake_jitan_server.dart';

/// Period (Figma 35:57, 48:2, 48:49, 398:6, 99:56, 99:121, 100:2), against
/// the fake server. "Today" is Thursday 22 October 2026.
void main() {
  late TestHarness h;
  late DateTime now;

  setUp(() {
    now = DateTime(2026, 10, 22, 9);
    h = TestHarness(clock: () => now);
    h.server.issuedTokens.add('stored-token');
    h.store.values
      ..['session.token'] = 'stored-token'
      ..['session.expiresAt'] = '2099-01-01T00:00:00.000Z';
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> startApp(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1170, 2532); // 390 × 844 logical
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(EmployeeApp(services: h.services));
    await settle(tester);
  }

  Future<void> tap(WidgetTester tester, String text, {bool last = false}) async {
    final finder = last ? find.text(text).last : find.text(text).first;
    await tester.ensureVisible(finder);
    await tester.tap(finder);
    await settle(tester);
  }

  Future<void> view(WidgetTester tester, String name) async {
    await tester.tap(find.descendant(of: find.byType(PeriodViewSwitch), matching: find.text(name)));
    await settle(tester);
  }

  Map<String, Object?> time(String date, String local, String utc) => {
    'actualId': 1,
    'actual': '${date}T$utc:00.000Z',
    'rounded': '${date}T$utc:00.000Z',
    'method': 'manual',
    'enteredByHand': false,
    'actualLocal': local,
    'roundedLocal': local,
  };

  /// Tuesday 20 October: 08:00 to 16:00 in the app.
  void completeTuesday() {
    h.server.pastDays['2026-10-20'] = (
      {
        'employeeId': 1,
        'employeeCode': '',
        'date': '2026-10-20',
        'status': 'complete',
        'start': time('2026-10-20', '08:00', '06:00'),
        'finish': time('2026-10-20', '16:00', '14:00'),
        'events': [
          {'atLocal': '08:00', 'boundary': 'start', 'kind': 'registered', 'active': true, 'method': 'manual'},
          {'atLocal': '16:00', 'boundary': 'finish', 'kind': 'registered', 'active': true, 'method': 'manual'},
        ],
      },
      450,
    );
  }

  /// Wednesday 21 October: started 08:00, no finish.
  void missingFinishYesterday() {
    h.server.pastDays['2026-10-21'] = (
      {
        'employeeId': 1,
        'employeeCode': '',
        'date': '2026-10-21',
        'status': 'missing_finish',
        'start': {
          'actualId': 90,
          'actual': '2026-10-21T06:03:00.000Z',
          'rounded': '2026-10-21T06:00:00.000Z',
          'method': 'manual',
          'enteredByHand': false,
          'actualLocal': '08:03',
          'roundedLocal': '08:00',
        },
        'events': [
          {'atLocal': '08:03', 'boundary': 'start', 'kind': 'registered', 'active': true, 'method': 'manual'},
        ],
      },
      null,
    );
  }

  testWidgets('Period from the bar: this day, Home’s total and the timeline with its stamps', (tester) async {
    await startApp(tester);
    await tap(tester, 'Start work');
    now = DateTime(2026, 10, 22, 11, 30);

    await tap(tester, 'Period');
    expect(find.text('Thursday 22 October'), findsOneWidget);
    expect(find.text('Day'), findsOneWidget);
    expect(find.text('Registered today'), findsOneWidget);
    expect(find.text('2h 30m'), findsOneWidget);
    expect(find.text('Working since 09:00'), findsOneWidget);
    expect(find.text('Timeline'), findsOneWidget);
    expect(find.text('Started'), findsOneWidget);
    expect(find.text('In the app'), findsOneWidget);
    expect(find.text('Break · 30 min'), findsNothing, reason: 'the break starts at 12:00, still to come');
    expect(find.byType(DaySplitBar), findsNothing, reason: 'one kind of work says nothing new');

    await tap(tester, 'Home');
    expect(find.textContaining('You’re working'), findsOneWidget);
  });

  testWidgets('nothing yet today: the quiet clock in the middle of the room with "Not started yet" and the plan (Figma 1900:214)', (tester) async {
    await startApp(tester);
    await tap(tester, 'Period');
    expect(find.byType(PeriodNothingYet), findsOneWidget);
    expect(find.byType(DayClock), findsOneWidget);
    expect(find.text('Registered today'), findsOneWidget);
    expect(find.text('Not started yet'), findsOneWidget);
    expect(find.text('Planned 08:00 – 16:30 · 30 min break'), findsOneWidget);
    expect(find.text('0h 00m'), findsNothing, reason: 'no zero total on an empty day');
    expect(find.text('Nothing registered yet today.'), findsNothing);
    expect(find.byType(JitanMobileButton), findsNothing, reason: 'Home stays the place to start');
    final clock = tester.getCenter(find.byType(DayClock));
    expect(clock.dx, closeTo(195, 0.5));
    expect(tester.getCenter(find.text('Not started yet')).dx, closeTo(195, 0.5));
  });

  testWidgets('nothing planned today: "Nothing planned today" under the quiet clock (Figma 1900:436)', (tester) async {
    h.server
      ..scheduledStart = null
      ..scheduledFinish = null
      ..breakMinutes = null;
    await startApp(tester);
    await tap(tester, 'Period');
    expect(find.text('Nothing planned today'), findsOneWidget);
    expect(find.text('No work is planned on this day.'), findsOneWidget);
    expect(find.byType(DayClock), findsOneWidget);
  });

  testWidgets('a correction waiting for HR says so in the timeline; once approved it does not', (tester) async {
    h.server.registrations.add({'boundary': 'start', 'entry': 'corrected', 'at': DateTime(2026, 10, 22, 8).toUtc().toIso8601String(), 'reason': 'Forgot'});
    h.server.firstDay = false;
    await startApp(tester);
    await tap(tester, 'Period');
    expect(find.text('Start corrected'), findsOneWidget);
    expect(find.text('Waiting for HR'), findsOneWidget);
    // Running, as on Home: the same total, not "Not counted yet" (D39).
    expect(find.text('Working since 08:00'), findsOneWidget);
    expect(find.text('Not counted yet'), findsNothing);
    expect(find.text('1h 00m'), findsOneWidget, reason: '08:00 to 09:00');
    expect(find.text('“Forgot”'), findsOneWidget, reason: 'the employee’s reason');

    // Approved: the request stays in the timeline as history, no longer waiting.
    h.server.registrations.single['entry'] = 'now';
    await view(tester, 'Week');
    await view(tester, 'Day');
    expect(find.text('Waiting for HR'), findsNothing);
  });

  testWidgets('this week: the total, a bar per day, the days and a day with its stamps', (tester) async {
    completeTuesday();
    h.server.pastActivities['2026-10-20'] = const [
      ActivityEntry(timeLocal: '09:15', kind: ActivityKind.clientOnSite, projectName: 'P-1057 Cooling towers', placeName: 'Engis'),
      ActivityEntry(timeLocal: '13:00', kind: ActivityKind.transport, metres: 36000, minutes: 45),
    ];
    // A registration switched off doesn't count: not a moment of the day.
    (h.server.pastDays['2026-10-20']!.$1['events']! as List).add(
      {'atLocal': '12:10', 'boundary': 'finish', 'kind': 'registered', 'active': false, 'method': 'manual'},
    );
    await startApp(tester);
    await tap(tester, 'Period');
    await view(tester, 'Week');

    expect(find.text('19–25 October 2026'), findsOneWidget);
    expect(find.text('Registered this week'), findsOneWidget);
    expect(find.text('7h 30m'), findsWidgets, reason: 'the week total and Tuesday');
    expect(find.text('Planned 40h'), findsOneWidget);
    expect(find.text('Tue 20'), findsOneWidget);
    expect(find.text('Fri 23'), findsNothing, reason: 'no future days in the list');
    // Home's ring per day instead of bars, and the days plain on the page (Figma 1857:2).
    expect(find.byType(WeekRings), findsOneWidget);
    expect(find.byType(PhoneListCard), findsNothing);
    expect(
      tester.getTopLeft(find.byType(WeekRings)).dy,
      inExclusiveRange(tester.getTopLeft(find.text('Planned 40h')).dy, tester.getTopLeft(find.text('Tue 20')).dy),
    );

    await tap(tester, 'Tue 20');
    expect(find.text('Tuesday 20 October'), findsOneWidget);
    expect(find.text('08:00 – 16:00'), findsOneWidget);
    expect(find.text('Planned 8h 00m · 30 min break'), findsOneWidget);
    // The day's stamps: start, what it went on, the automatic break, finish.
    expect(find.text('Client · On site'), findsOneWidget);
    expect(find.text('P-1057 Cooling towers · Engis'), findsOneWidget);
    expect(find.text('Transport'), findsOneWidget);
    expect(find.text('45 min · 36 km'), findsOneWidget, reason: 'the trip’s time and distance, the same for everyone (Figma 1911:3)');
    expect(find.text('12:10'), findsNothing, reason: 'a finish switched off is not shown');
    expect(find.text('Break · 30 min'), findsOneWidget);
    expect(find.text('Automatic, from your schedule'), findsOneWidget);
    expect(find.text('Finished'), findsOneWidget);
    // Brand colours only (Figma 1897:192): Started vermilion, Finished a full
    // ink dot; no green or blue left on the timeline.
    final dots = tester
        .widgetList<Container>(find.byType(Container))
        .map((c) => c.decoration)
        .whereType<BoxDecoration>()
        .where((d) => d.shape == BoxShape.circle)
        .map((d) => d.color)
        .toList();
    expect(dots, contains(JitanColors.vermilion));
    expect(dots, contains(JitanColors.ink));
    expect(dots, isNot(contains(JitanColors.success)));
    expect(dots, isNot(contains(JitanColors.info)));
    final order = ['08:00', '09:15', '12:00', '13:00', '16:00'].map((t) => tester.getTopLeft(find.text(t)).dy).toList();
    expect(order, [...order]..sort(), reason: 'oldest first');
    expect(find.byType(DaySplitBar), findsNothing, reason: 'the server sent no split for this day');
    expect(find.byType(DayClock), findsNothing, reason: 'a full day needs no clock');
    expect(tester.widget<DayTotal>(find.byType(DayTotal)).centred, isFalse, reason: 'and its total stays at the start of the line');
  });

  testWidgets('a day that was mixed shows how it splits under the total, as on Home (Figma 1854:98)', (tester) async {
    completeTuesday();
    h.server.pastSplits['2026-10-20'] = const ActivityBreakdown(clientMinutes: 185, internalMinutes: 73);
    await startApp(tester);
    await tap(tester, 'Period');
    await view(tester, 'Week');
    await tap(tester, 'Tue 20');

    expect(find.text('Client work 3h 05m'), findsOneWidget);
    expect(find.text('Internal work 1h 13m'), findsOneWidget);
    expect(
      tester.getTopLeft(find.byType(DaySplitBar)).dy,
      inExclusiveRange(tester.getTopLeft(find.text('7h 30m')).dy, tester.getTopLeft(find.text('Timeline')).dy),
    );
  });

  testWidgets('three kinds of work: one row each, name and time, nothing cut off (Figma 1912:115)', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    completeTuesday();
    h.server.pastSplits['2026-10-20'] = const ActivityBreakdown(clientMinutes: 185, internalMinutes: 133, otherMinutes: 132);
    await startApp(tester);
    await tap(tester, 'Period');
    await view(tester, 'Week');
    await tap(tester, 'Tue 20');

    for (final (name, time) in [('Client work', '3h 05m'), ('Internal work', '2h 13m'), ('Other work', '2h 12m')]) {
      expect(find.text(name), findsOneWidget);
      expect(find.text(time), findsOneWidget);
      expect(tester.getTopLeft(find.text(name)).dy, tester.getTopLeft(find.text(time)).dy, reason: 'on one row');
      final shown = tester.widget<Text>(find.text(name));
      final painter = TextPainter(text: TextSpan(text: shown.data, style: shown.style), textDirection: TextDirection.ltr, maxLines: 1)
        ..layout(maxWidth: tester.getSize(find.text(name)).width);
      expect(painter.didExceedMaxLines, isFalse, reason: '$name fits');
    }
  });

  testWidgets('the moving clocks stand still when the phone asks for less motion', (tester) async {
    missingFinishYesterday();
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await startApp(tester);
    await tap(tester, 'Period');
    await view(tester, 'Week');
    await tap(tester, 'Wed 21');

    expect(find.byType(DayClock), findsOneWidget);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('time away replaces the break: one stamp, never both (D34)', (tester) async {
    h.server.pastDays['2026-10-20'] = (
      {
        'employeeId': 1,
        'employeeCode': '',
        'date': '2026-10-20',
        'status': 'complete',
        'start': time('2026-10-20', '08:00', '06:00'),
        'finish': time('2026-10-20', '16:00', '14:00'),
        'awayMinutes': 38,
        'events': [
          {'atLocal': '08:00', 'boundary': 'start', 'kind': 'registered', 'active': true, 'method': 'geofence'},
          {'atLocal': '12:03', 'boundary': 'finish', 'kind': 'registered', 'active': true, 'method': 'geofence'},
          {'atLocal': '12:41', 'boundary': 'start', 'kind': 'registered', 'active': true, 'method': 'geofence'},
          {'atLocal': '16:00', 'boundary': 'finish', 'kind': 'registered', 'active': true, 'method': 'geofence'},
        ],
      },
      442,
    );
    await startApp(tester);
    await tap(tester, 'Period');
    await view(tester, 'Week');
    await tap(tester, 'Tue 20');

    expect(find.text('7h 22m'), findsOneWidget);
    expect(find.text('Planned 8h 00m · 38 min away instead of the 30 min break'), findsOneWidget);
    expect(find.text('Time away · 38 min'), findsOneWidget);
    expect(find.text('Replaces your break'), findsOneWidget);
    expect(find.text('Break · 30 min'), findsNothing);
    expect(find.text('Started'), findsOneWidget, reason: 'coming back is part of the time away');
    expect(find.text('Finished'), findsOneWidget);
    expect(find.text('Automatically'), findsNWidgets(2));
  });

  testWidgets('this month: the total with how far the month is, a ring on the days with time, and a row per day that needs you (Figma 1869:2)', (tester) async {
    completeTuesday();
    missingFinishYesterday();
    await startApp(tester);
    await tap(tester, 'Period');
    await view(tester, 'Month');

    expect(find.text('October 2026'), findsOneWidget);
    expect(find.text('Registered this month'), findsOneWidget);
    expect(find.text('of 176h planned'), findsOneWidget, reason: '22 weekdays × 8h');
    final total = tester.widget<DayTotal>(find.byType(DayTotal));
    expect(tester.widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator)).value, total.progress);
    expect(total.progress, inExclusiveRange(0, 1));
    expect(find.text('31'), findsOneWidget);

    final calendar = tester.widget<PeriodMonthCalendar>(find.byType(PeriodMonthCalendar));
    MyPeriodDay day(int d) => calendar.days.firstWhere((x) => x.date.day == d);
    expect(calendar.markOf(day(22)), MonthDayMark.today);
    expect(calendar.markOf(day(21)), MonthDayMark.needsYou);
    expect(calendar.markOf(day(20)), MonthDayMark.worked);
    expect(calendar.markOf(day(23)), MonthDayMark.plain, reason: 'still to come: only its number');
    BoxDecoration ring(String d) => tester
        .widget<Container>(find.ancestor(of: find.descendant(of: find.byType(PeriodMonthCalendar), matching: find.text(d)), matching: find.byType(Container)).first)
        .decoration! as BoxDecoration;
    expect(ring('22').color, JitanColors.ink, reason: 'today is the dark disc');
    expect((ring('21').border! as Border).top.color, JitanColors.warning);
    expect((ring('20').border! as Border).top.color, JitanColors.ink);
    expect((ring('23').border, ring('23').color), (null, null));

    // No legend: the amber day is a row to tap, and opens its day.
    expect(find.text('Needs you'), findsNothing);
    expect(find.text('Wednesday 21'), findsOneWidget);
    expect(find.descendant(of: find.byType(PeriodNeedsYou), matching: find.text('Finish missing')), findsOneWidget);
    await tap(tester, 'Wednesday 21');
    expect(find.text('Your finish time is missing.'), findsOneWidget);
  });

  testWidgets('Day, Week and Month are plain words; the chosen one is dark with the line under it', (tester) async {
    await startApp(tester);
    await tap(tester, 'Period');
    TextStyle style(String name) => tester.widget<Text>(find.descendant(of: find.byType(PeriodViewSwitch), matching: find.text(name))).style!;
    Rect word(String name) => tester.getRect(find.descendant(of: find.byType(PeriodViewSwitch), matching: find.text(name)));
    Rect line() => tester.getRect(find.descendant(of: find.byType(PeriodViewSwitch), matching: find.byType(AnimatedPositioned)));
    expect((style('Day').color, style('Day').fontWeight), (JitanColors.ink, FontWeight.w600));
    expect(style('Month').color, JitanColors.inkMuted);
    expect((line().left, line().width), (word('Day').left, word('Day').width));
    final before = word('Month');

    await view(tester, 'Month');
    expect(style('Month').color, JitanColors.ink);
    expect(style('Day').color, JitanColors.inkMuted);
    expect((line().left, line().width), (word('Month').left, word('Month').width), reason: 'the line went to the chosen word');
    expect(word('Month'), before, reason: 'the words stay where they are');
    expect(tester.getSize(find.byType(PeriodViewSwitch)).height, greaterThanOrEqualTo(44), reason: 'a full touch target');
  });

  testWidgets('a missing finish yesterday: the day offers to add it, on a page; it goes to HR', (tester) async {
    missingFinishYesterday();
    await startApp(tester);
    await tap(tester, 'Period');
    await view(tester, 'Week');
    expect(find.text('Finish missing'), findsOneWidget, reason: 'in the list, in amber');

    await tap(tester, 'Wed 21');
    expect(find.text('Your finish time is missing.'), findsOneWidget);
    expect(find.text('Not counted yet'), findsOneWidget);
    expect(find.text('Started 08:00 · planned finish 16:30'), findsOneWidget);
    expect(find.text('Break · 30 min'), findsNothing, reason: 'the break counts once the day has a finish');
    // On top, under the line: the clock, from the start towards the planned
    // finish, the amber dot where the finish should be (Figma 1854:302).
    final clock = tester.widget<DayClock>(find.byType(DayClock));
    expect((clock.from, clock.to, clock.missing), (8 * 60.0, 16.5 * 60, 16.5 * 60));
    expect(tester.hasRunningAnimations, isTrue);
    expect(
      tester.getCenter(find.byType(DayClock)).dy,
      inExclusiveRange(
        tester.getBottomLeft(find.text('Your finish time is missing.')).dy,
        tester.getTopLeft(find.text('Not counted yet')).dy,
      ),
    );
    await tap(tester, 'Add your finish time');

    expect(find.text('When did you finish?'), findsOneWidget);
    expect(find.text('Wednesday 21 October. You started at 08:03.'), findsOneWidget);
    expect(find.text('Scheduled finish 16:30'), findsOneWidget);
    final send = find.widgetWithText(FilledButton, 'Send to HR');
    expect(tester.widget<FilledButton>(send).onPressed, isNull, reason: 'no reason yet');
    // The clock on top shows the time being entered on the planned day,
    // open where the break is (Figma 1858:177).
    EntryClock entryClock() => tester.widget<EntryClock>(find.byType(EntryClock));
    expect(entryClock().time, (16, 30));
    expect(entryClock().planned, [(8 * 60.0, 12 * 60.0), (12.5 * 60, 16.5 * 60)]);
    expect(tester.getBottomLeft(find.byType(EntryClock)).dy, lessThan(tester.getTopLeft(find.text('Finish time')).dy));
    await tester.enterText(find.byType(TextField).at(0), '15');
    await tester.pump();
    expect(entryClock().time, (15, 30), reason: 'the hands follow the digits');
    await tester.enterText(find.byType(TextField).at(0), '');
    await tester.pump();
    expect(entryClock().time, isNull, reason: 'no hands without a whole time');
    await tap(tester, 'Use it');

    await tester.enterText(find.byType(TextField).last, 'Forgot to tap Finish.');
    await tester.pump();
    await tap(tester, 'Send to HR');

    final sent = h.server.registrations.single;
    expect((sent['boundary'], sent['entry'], sent['reason']), ('finish', 'corrected', 'Forgot to tap Finish.'));
    expect(sent['at'], DateTime(2026, 10, 21, 16, 30).toUtc().toIso8601String(), reason: 'the scheduled finish, on that day');
    expect(find.text('When did you finish?'), findsNothing);
  });

  testWidgets('a finish sent to HR is there in grey until HR approves it, with the day as a still clock on top (Figma 1860:2)', (tester) async {
    missingFinishYesterday();
    final (day, _) = h.server.pastDays['2026-10-21']!;
    day['status'] = 'pending_review';
    day['pending'] = [
      {'id': 91, 'boundary': 'finish', 'requested': '2026-10-21T14:30:00.000Z', 'requestedLocal': '16:30', 'reason': 'Forgot to tap Finish.'},
    ];
    (day['events']! as List).add({
      'atLocal': '16:30',
      'boundary': 'finish',
      'kind': 'correction_requested',
      'active': true,
      'method': 'manual',
      'reason': 'Forgot to tap Finish.',
    });
    await startApp(tester);
    await tap(tester, 'Period');
    await view(tester, 'Week');
    await tap(tester, 'Wed 21');

    expect(find.text('Your correction waits for HR.'), findsOneWidget);
    expect(find.text('Add your finish time'), findsNothing);
    for (final grey in ['16:30', 'Finish corrected']) {
      expect(tester.widget<Text>(find.text(grey)).style?.color, JitanColors.waitingText, reason: grey);
    }
    expect(tester.widget<Text>(find.text('Waiting for HR')).style?.color, JitanColors.warning);
    expect(tester.widget<Text>(find.text('Started')).style?.color, isNot(JitanColors.waitingText));
    final waiting = tester.widget<DayClock>(find.byType(DayClock));
    expect((waiting.waits, waiting.from, waiting.to, waiting.missing), (true, 8 * 60.0 + 3, 16.5 * 60, 16.5 * 60));
    expect(tester.hasRunningAnimations, isFalse, reason: 'nothing is missing, so it stands still');
    expect(tester.getBottomLeft(find.byType(DayClock)).dy, lessThan(tester.getTopLeft(find.text('Not counted yet')).dy));
    expect(tester.widget<DayTotal>(find.byType(DayTotal)).centred, isTrue, reason: 'in the middle, under the clock');
  });

  testWidgets('a planned day with nothing registered: "Not counted yet" is in the middle, under the clock', (tester) async {
    h.server.pastDays.remove('2026-10-19');
    await startApp(tester);
    await tap(tester, 'Period');
    await view(tester, 'Week');
    await tap(tester, 'Mon 19');

    expect(find.text('Nothing was registered this day.'), findsOneWidget);
    final middle = tester.getCenter(find.byType(DayClock)).dx;
    expect(tester.getCenter(find.text('Not counted yet')).dx, moreOrLessEquals(middle, epsilon: 1));
    expect(tester.getCenter(find.text('Registered')).dx, moreOrLessEquals(middle, epsilon: 1));
    expect(tester.getTopLeft(find.text('Registered')).dy, greaterThan(tester.getBottomLeft(find.byType(DayClock)).dy));

    // Under the clock of a missing time too; the timeline stays at the start.
    missingFinishYesterday();
    await tester.tap(find.byTooltip('Next day'));
    await settle(tester);
    await tester.tap(find.byTooltip('Next day'));
    await settle(tester);
    expect(find.text('Your finish time is missing.'), findsOneWidget);
    expect(tester.getCenter(find.text('Not counted yet')).dx, moreOrLessEquals(middle, epsilon: 1));
    expect(tester.getCenter(find.text('Started 08:00 · planned finish 16:30')).dx, moreOrLessEquals(middle, epsilon: 1));
    expect(tester.getTopLeft(find.text('Timeline')).dx, 24);
  });

  testWidgets('a day without anything, and the arrows either side of the date stop at today', (tester) async {
    await startApp(tester);
    await tap(tester, 'Period');
    await view(tester, 'Week');
    await tap(tester, 'Mon 19');

    await tester.tap(find.byTooltip('Previous day'));
    await settle(tester);
    await tester.tap(find.byTooltip('Previous day'));
    await settle(tester);
    expect(find.text('Saturday 17 October'), findsOneWidget);
    expect(find.text('No work was planned and nothing was registered.'), findsOneWidget);
    expect(tester.widget<DayClock>(find.byType(DayClock)).missing, isNull, reason: 'the empty clock (Figma 1854:367)');

    for (var i = 0; i < 5; i++) {
      await tester.tap(find.byTooltip('Next day'));
      await settle(tester);
    }
    expect(find.text('Thursday 22 October'), findsOneWidget);
    expect(tester.widget<IconButton>(find.widgetWithIcon(IconButton, Icons.chevron_right)).onPressed, isNull, reason: 'no future days');
  });

  testWidgets('a day that couldn’t load keeps its date and offers Try again at the bottom (Figma 1608:2)', (tester) async {
    completeTuesday();
    await startApp(tester);
    await tap(tester, 'Period');
    await view(tester, 'Week');
    h.server.dropNext.add('/me/period');
    await tap(tester, 'Tue 20');

    expect(find.text('Tuesday 20 October'), findsOneWidget, reason: 'the date stays');
    expect(find.text('This day couldn’t be loaded. Check your connection.'), findsOneWidget);
    expect(find.text('Timeline'), findsNothing);
    expect(find.byTooltip('Previous day'), findsOneWidget);

    await tap(tester, 'Try again');
    expect(find.text('This day couldn’t be loaded. Check your connection.'), findsNothing);
    expect(find.text('Try again'), findsNothing);
    expect(find.text('Timeline'), findsOneWidget);
  });

  testWidgets('a swipe changes the day too, and also stops at today', (tester) async {
    await startApp(tester);
    await tap(tester, 'Period');
    await view(tester, 'Week');
    await tap(tester, 'Wed 21');
    expect(find.text('Wednesday 21 October'), findsOneWidget);

    await tester.fling(find.byType(SingleChildScrollView).last, const Offset(300, 0), 1000);
    await settle(tester);
    expect(find.text('Tuesday 20 October'), findsOneWidget, reason: 'swiping right: the day before');

    for (var i = 0; i < 3; i++) {
      await tester.fling(find.byType(SingleChildScrollView).last, const Offset(-300, 0), 1000);
      await settle(tester);
    }
    expect(find.text('Thursday 22 October'), findsOneWidget, reason: 'no swiping past today');
  });

  testWidgets('the tab bar on a day’s details works: Home closes the day and shows Home', (tester) async {
    await startApp(tester);
    await tap(tester, 'Period');
    await view(tester, 'Week');
    await tap(tester, 'Mon 19');
    expect(find.text('Monday 19 October'), findsOneWidget);

    await tap(tester, 'Home');
    expect(find.text('Monday 19 October'), findsNothing, reason: 'the day closed');
    expect(find.text('Start work'), findsOneWidget);

    await tap(tester, 'Period');
    await view(tester, 'Week');
    await tap(tester, 'Mon 19');
    await tap(tester, 'Period', last: true);
    expect(find.text('Monday 19 October'), findsNothing, reason: 'Period again: back to the tab');
    expect(find.byType(PeriodViewSwitch), findsOneWidget);
  });

  testWidgets('Period fits a small phone (320 × 568) without overflowing', (tester) async {
    completeTuesday();
    missingFinishYesterday();
    tester.view.physicalSize = const Size(640, 1136);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(EmployeeApp(services: h.services));
    await settle(tester);
    await tap(tester, 'Period');
    for (final v in ['Week', 'Month', 'Day']) {
      await view(tester, v);
    }
    await view(tester, 'Week');
    await tap(tester, 'Wed 21');
    await tap(tester, 'Add your finish time');
    expect(find.text('When did you finish?'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
