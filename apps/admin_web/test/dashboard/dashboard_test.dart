import 'package:admin_web/src/period/chosen_period.dart';
import 'package:admin_web/src/period/period_text.dart';
import 'package:admin_web/src/dashboard/dashboard_screen.dart';
import 'package:admin_web/src/period/period_button.dart';
import 'package:admin_web/src/dashboard/dashboard_attention.dart';
import 'package:admin_web/src/dashboard/dashboard_card.dart';
import 'package:admin_web/src/dashboard/dashboard_changes_card.dart';
import 'package:admin_web/src/dashboard/dashboard_chart_view.dart';
import 'package:admin_web/src/dashboard/dashboard_company_card.dart';
import 'package:admin_web/src/dashboard/dashboard_customise_panel.dart';
import 'package:admin_web/src/dashboard/dashboard_timeline_filter.dart';
import 'package:admin_web/src/dashboard/dashboard_where_card.dart';
import 'package:admin_web/src/l10n/admin_text_keys.dart';
import 'package:admin_web/src/dashboard/dashboard_over_under_card.dart';
import 'package:admin_web/src/dashboard/dashboard_projects_card.dart';
import 'package:admin_web/src/dashboard/dashboard_right_now.dart';
import 'package:admin_web/src/dashboard/dashboard_shares_card.dart';
import 'package:admin_web/src/dashboard/dashboard_timeline_card.dart';
import 'package:admin_web/src/dashboard/dashboard_worked_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:jitan_api_client/jitan_api_client.dart';
import 'package:jitan_core/jitan_core.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../support/fake_dashboard.dart';

final _today = DateTime(2026, 10, 31, 9);

Future<void> _pump(WidgetTester tester, FakeDashboardApi api, {SessionStore? store, String? firstName = 'Hanne', DateTime? now}) async {
  tester.view.physicalSize = const Size(1440, 1100);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    TranslationScope(
      translations: Translations.english(),
      child: MaterialApp(
        theme: JitanTheme.web(),
        home: Scaffold(
          body: DashboardScreen(api: api, store: store ?? MemorySessionStore(), firstName: firstName, today: () => now ?? _today),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump();
}

/// The period button at the top; the period's name is also over the chart.
final _periodButton = find.byType(PeriodButton);

/// Opens the period's picker, on its heading under Today.
Future<void> _openPicker(WidgetTester tester) async {
  await tester.ensureVisible(_periodButton);
  await tester.pump();
  await tester.tap(_periodButton);
}

void main() {
  group('periods', () {
    (DateTime, DateTime) of(PeriodPreset preset) {
      final period = ChosenPeriod.of(preset, DateTime(2026, 3, 31, 15));
      return (period.from, period.to);
    }

    test('each shortcut, from a day at the end of a month', () {
      final today = DateTime(2026, 3, 31);
      expect(of(PeriodPreset.today), (today, today));
      expect(of(PeriodPreset.yesterday), (DateTime(2026, 3, 30), DateTime(2026, 3, 30)));
      expect(of(PeriodPreset.last7Days), (DateTime(2026, 3, 25), today));
      expect(of(PeriodPreset.last30Days), (DateTime(2026, 3, 2), today));
      expect(of(PeriodPreset.thisMonth), (DateTime(2026, 3), today));
      expect(of(PeriodPreset.lastMonth), (DateTime(2026, 2), DateTime(2026, 2, 28)));
      expect(of(PeriodPreset.thisYear), (DateTime(2026), today));
    });

    test('last month in January is December', () {
      final period = ChosenPeriod.of(PeriodPreset.lastMonth, DateTime(2026, 1, 15));

      expect((period.from, period.to), (DateTime(2025, 12), DateTime(2025, 12, 31)));
    });

    test('a shortcut comes back moved on; custom days stay', () {
      final later = DateTime(2026, 11, 2);

      expect(ChosenPeriod.decode('last7Days', later).to, later);
      final custom = ChosenPeriod(PeriodPreset.custom, DateTime(2026, 9, 1), DateTime(2026, 9, 5));
      final back = ChosenPeriod.decode(custom.encode(), later);
      expect((back.preset, back.from, back.to), (PeriodPreset.custom, custom.from, custom.to));
    });

    test('anything unusable falls back to the last 7 days', () {
      for (final value in [null, 'nonsense', 'custom', 'x:y', '2026-12-01:2026-12-02']) {
        expect(ChosenPeriod.decode(value, _today).preset, PeriodPreset.last7Days, reason: '$value');
      }
    });

    test('reversed, future and too long periods are not valid', () {
      ChosenPeriod p(DateTime from, DateTime to) => ChosenPeriod(PeriodPreset.custom, from, to);

      expect(p(DateTime(2026, 10, 2), DateTime(2026, 10, 1)).isValid(_today), isFalse);
      expect(p(DateTime(2026, 10, 2), DateTime(2026, 11, 1)).isValid(_today), isFalse);
      expect(p(DateTime(2025, 10, 30), DateTime(2026, 10, 31)).isValid(_today), isFalse);
      expect(p(DateTime(2025, 10, 31), DateTime(2026, 10, 31)).isValid(_today), isTrue);
    });
  });

  testWidgets('opens on the last 7 days: Today, Worked vs planned and what needs you (Figma V11 1799:2)', (tester) async {
    final api = FakeDashboardApi();

    await _pump(tester, api);

    expect(api.calls, [(DateTime(2026, 10, 25), DateTime(2026, 10, 31))]);
    expect(find.text('Good morning, Hanne'), findsOneWidget);
    expect(find.text('Saturday 31 October'), findsOneWidget);
    expect(find.text('Last 7 days'), findsWidgets);
    expect(find.text('25 – 31 Oct 2026'), findsOneWidget);
    expect(find.text('Today'), findsOneWidget);
    expect(find.text('Live · 09:00'), findsOneWidget);
    expect(find.descendant(of: find.byType(DashboardRightNow), matching: find.text('Right now')), findsOneWidget);
    expect(find.text('Live'), findsOneWidget);
    expect(find.text('120'), findsOneWidget, reason: 'everyone scheduled, in the ring');
    expect(find.text('scheduled'), findsOneWidget);
    for (final (label, n) in [('Working', '98'), ('Finished', '8'), ('Not started', '14')]) {
      expect(find.descendant(of: find.byType(DashboardRightNow), matching: find.text(label)), findsOneWidget, reason: label);
      expect(find.text(n), findsOneWidget, reason: n);
    }
    expect(find.text('Worked vs planned'), findsOneWidget);
    expect(find.text('3,127h'), findsOneWidget);
    expect(find.text('98% of the 3,200h planned so far'), findsOneWidget);
    expect(find.text('Needs you'), findsOneWidget);
    expect(find.text('21 things'), findsOneWidget, reason: '2 corrections, 4 days, 15 not set up');
    expect(find.text('Corrections waiting'), findsOneWidget);
    expect(find.text('Days to review'), findsOneWidget);
    expect(find.text('Not set up yet'), findsOneWidget);
    expect(find.text('15'), findsOneWidget, reason: '124 employees, 109 set up');
    for (final gone in ['RIGHT NOW', 'Needs attention', 'Companies', 'Attendance', 'Dashboard']) {
      expect(find.text(gone), findsNothing, reason: gone);
    }
  });

  testWidgets('the greeting follows the hour, and is plain without a name', (tester) async {
    await _pump(tester, FakeDashboardApi(), now: DateTime(2026, 10, 31, 14));
    expect(find.text('Good afternoon, Hanne'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await _pump(tester, FakeDashboardApi(), now: DateTime(2026, 10, 31, 19), firstName: null);
    expect(find.text('Good evening'), findsOneWidget);
  });

  group('Today follows the part of the day', () {
    testWidgets('morning: who is not in yet and who started late, each list with its count (Figma V10.3)', (tester) async {
      await _pump(tester, FakeDashboardApi());
      final today = find.byType(DashboardRightNow);
      Finder inToday(String text) => find.descendant(of: today, matching: find.text(text));

      expect(inToday('Not in yet'), findsOneWidget);
      expect(inToday('Nicolas Lambert'), findsOneWidget);
      expect(inToday('Start 07:30 · no registration'), findsOneWidget);
      expect(inToday('1 h 30 min'), findsOneWidget, reason: 'since their start, at 09:00');
      expect(inToday('Started late'), findsOneWidget);
      expect(inToday('Sofie Claeys'), findsOneWidget);
      expect(inToday('Started 08:25 · plan 08:00'), findsOneWidget);
      expect(inToday('25 min'), findsOneWidget);
      expect(inToday('Hanne Claes'), findsNothing, reason: 'on time: nothing for HR');
      expect(inToday('TDU'), findsNothing, reason: 'nothing planned, nothing passed');
      // Who is not in is the one count in vermilion; nothing under the ring
      // repeats the lists.
      final counts = tester.widgetList<Text>(find.descendant(of: today, matching: find.text('1'))).toList();
      expect(counts.map((t) => t.style?.color), [JitanColors.vermilion, isNot(JitanColors.vermilion)]);
      expect(find.textContaining('not in, their start'), findsNothing);
      expect(find.text('1 started late'), findsNothing);
      expect(
        tester.widget<Text>(inToday('1 h 30 min')).style?.color,
        isNot(JitanColors.vermilion),
        reason: 'quiet values',
      );
    });

    testWidgets('how today\'s starts were registered runs along the bottom', (tester) async {
      await _pump(tester, FakeDashboardApi());

      expect(find.text('Registered by'), findsOneWidget);
      expect(find.text('2 tablet', findRichText: true), findsOneWidget);
      expect(find.text('1 app', findRichText: true), findsOneWidget);
      expect(find.textContaining('automatically', findRichText: true), findsNothing, reason: 'nobody, so not named');
      expect(find.text('Where'), findsNothing, reason: 'nobody\'s place is known');

      await tester.pumpWidget(const SizedBox());
      await _pump(tester, FakeDashboardApi()..answer = dashboardWith(people: dashboardPeople.take(2).toList()));
      expect(find.text('Registered by'), findsNothing, reason: 'no start yet');
    });

    testWidgets('midday adds who is travelling', (tester) async {
      const people = [
        DashboardPerson(
          id: 1,
          firstName: 'Hanne',
          lastName: 'Claes',
          code: 'HCL',
          status: DashboardPersonStatus.working,
          start: '08:00',
          travellingSince: '11:40',
        ),
      ];
      await _pump(tester, FakeDashboardApi()..answer = dashboardWith(people: people, dayPart: DashboardDayPart.midday));

      expect(find.text('Travelling'), findsOneWidget);
      expect(find.descendant(of: find.byType(DashboardRightNow), matching: find.text('Travelling since 11:40')), findsOneWidget);
    });

    testWidgets('afternoon: early finishes and travel, then who has no registration', (tester) async {
      const people = [
        DashboardPerson(
          id: 4,
          firstName: 'Nicolas',
          lastName: 'Lambert',
          code: 'NLA',
          status: DashboardPersonStatus.notStarted,
          plannedStart: '07:30',
          startPassed: true,
        ),
        DashboardPerson(
          id: 6,
          firstName: 'Maxime',
          lastName: 'Leroy',
          code: 'MLE',
          status: DashboardPersonStatus.finished,
          plannedFinish: '16:00',
          start: '07:30',
          finish: '15:10',
          minutesEarly: 50,
        ),
      ];
      await _pump(
        tester,
        FakeDashboardApi()..answer = dashboardWith(people: people, dayPart: DashboardDayPart.afternoon),
        now: DateTime(2026, 10, 31, 15, 30),
      );

      expect(find.text('Finishing today'), findsOneWidget);
      expect(find.text('Finished 15:10 · plan 16:00'), findsOneWidget);
      expect(find.text('50 min early'), findsOneWidget);
      expect(find.text('1 finished early'), findsNothing, reason: 'in its list already');
      expect(find.text('No registration today'), findsOneWidget);
      expect(find.descendant(of: find.byType(DashboardRightNow), matching: find.text('Nicolas Lambert')), findsOneWidget);
      expect(find.text('Not in yet'), findsNothing);
      expect(
        tester.getTopLeft(find.text('Finishing today')).dy,
        lessThan(tester.getTopLeft(find.text('No registration today')).dy),
      );
    });

    testWidgets('evening: whose day is not finished, and for how long past the plan', (tester) async {
      const people = [
        DashboardPerson(
          id: 1,
          firstName: 'Hanne',
          lastName: 'Claes',
          code: 'HCL',
          status: DashboardPersonStatus.working,
          plannedFinish: '16:00',
          start: '07:30',
          pastFinish: true,
        ),
      ];
      await _pump(
        tester,
        FakeDashboardApi()..answer = dashboardWith(people: people, dayPart: DashboardDayPart.evening),
        now: DateTime(2026, 10, 31, 19),
      );

      expect(find.text('Not finished yet'), findsOneWidget);
      expect(find.text('Started 07:30 · plan until 16:00'), findsOneWidget);
      expect(find.text('3 h'), findsOneWidget);
      expect(find.text('1 still working past their finish'), findsNothing, reason: 'in its list already');
    });

    testWidgets('all as planned is one calm line; nobody scheduled says so', (tester) async {
      const onTime = [
        DashboardPerson(id: 1, firstName: 'Hanne', lastName: 'Claes', code: 'HCL', status: DashboardPersonStatus.working, start: '08:27'),
      ];
      await _pump(tester, FakeDashboardApi()..answer = dashboardWith(people: onTime));
      expect(find.text('Everyone scheduled has registered as planned.'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await _pump(tester, FakeDashboardApi()..answer = dashboardWith(working: 0, finished: 0, notStarted: 0, people: const []));
      expect(find.text('Nobody is scheduled today.'), findsOneWidget);
      expect(find.text('0'), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a list shows four people; the rest are in Time records', (tester) async {
      final people = [
        for (var i = 0; i < 6; i++)
          DashboardPerson(
            id: i,
            firstName: 'Person',
            lastName: '$i',
            code: 'P$i',
            status: DashboardPersonStatus.notStarted,
            plannedStart: '08:00',
            startPassed: true,
          ),
      ];
      await _pump(tester, FakeDashboardApi()..answer = dashboardWith(people: people));

      final today = find.byType(DashboardRightNow);
      expect(find.descendant(of: today, matching: find.text('Person 3')), findsOneWidget);
      expect(find.descendant(of: today, matching: find.text('Person 4')), findsNothing);
      expect(find.descendant(of: today, matching: find.text('6')), findsOneWidget);
      expect(find.text('See all in Time records'), findsOneWidget);
    });
  });

  group('today\'s timeline (Figma V10.3)', () {
    const travelling = DashboardPerson(
      id: 8,
      firstName: 'Tobias',
      lastName: 'Strand',
      code: 'TST',
      status: DashboardPersonStatus.working,
      plannedStart: '07:00',
      plannedFinish: '15:30',
      start: '07:00',
      travellingSince: '08:40',
      segments: [
        DashboardSegment(from: '07:00', to: '08:40', kind: DashboardSegmentKind.work, place: 'Workshop'),
        DashboardSegment(from: '08:40', kind: DashboardSegmentKind.travel, place: 'Havnegade'),
      ],
    );
    const moved = DashboardPerson(
      id: 9,
      firstName: 'Karin',
      lastName: 'Vest',
      code: 'KVE',
      status: DashboardPersonStatus.working,
      plannedStart: '07:00',
      plannedFinish: '15:30',
      start: '06:55',
      place: 'Havnegade',
      segments: [
        DashboardSegment(from: '06:55', to: '08:00', kind: DashboardSegmentKind.work, place: 'Workshop'),
        DashboardSegment(from: '08:00', to: '08:20', kind: DashboardSegmentKind.travel, place: 'Havnegade'),
        DashboardSegment(from: '08:20', kind: DashboardSegmentKind.work, place: 'Havnegade'),
      ],
    );
    final people = [...dashboardPeople, travelling, moved];

    Finder inTimeline(String text) => find.descendant(of: find.byType(DashboardTimelineCard), matching: find.text(text));

    testWidgets('under Right now, before the period; those who need attention first, each with their day in a few words', (tester) async {
      await _pump(tester, FakeDashboardApi()..answer = dashboardWith(people: people));

      expect(find.text('Today’s timeline'), findsOneWidget);
      expect(
        tester.getTopLeft(find.byType(DashboardTimelineCard)).dy,
        greaterThan(tester.getBottomLeft(find.byType(DashboardRightNow)).dy),
      );
      expect(
        tester.getBottomLeft(find.byType(DashboardTimelineCard)).dy,
        lessThan(tester.getTopLeft(_periodButton).dy),
      );
      expect(inTimeline('No registration · start 07:30'), findsOneWidget);
      expect(
        tester.widget<Text>(inTimeline('No registration · start 07:30')).style?.color,
        JitanColors.vermilion,
      );
      expect(inTimeline('Started 08:25, 25 min late'), findsOneWidget);
      expect(inTimeline('Travelling to Havnegade since 08:40'), findsOneWidget);
      expect(inTimeline('Workshop, then Havnegade'), findsOneWidget);
      expect(inTimeline('07:28 – 15:58'), findsOneWidget);
      expect(inTimeline('Since 08:27'), findsOneWidget);
      expect(inTimeline('Not started'), findsOneWidget, reason: 'nothing planned, nothing registered');
      double top(String name) => tester.getTopLeft(inTimeline(name)).dy;
      expect(top('Nicolas Lambert'), lessThan(top('Sofie Claeys')), reason: 'not in first, then late');
      expect(top('Sofie Claeys'), lessThan(top('Tobias Strand')), reason: 'then travelling');
      expect(top('Tobias Strand'), lessThan(top('Karin Vest')));
      expect(inTimeline('09:00'), findsNothing, reason: 'now is drawn, not a widget');
      expect(tester.takeException(), isNull);
    });

    testWidgets('where people are now runs along the bottom of Today', (tester) async {
      await _pump(tester, FakeDashboardApi()..answer = dashboardWith(people: people));

      expect(find.text('Where'), findsOneWidget);
      expect(find.text('1 at Havnegade', findRichText: true), findsOneWidget);
      expect(find.text('1 travelling', findRichText: true), findsOneWidget);
    });

    testWidgets('seven rows until See all; Fold keeps it folded in this browser', (tester) async {
      final many = [
        for (var i = 0; i < 9; i++)
          DashboardPerson(id: i, firstName: 'Person', lastName: '$i', code: 'P$i', status: DashboardPersonStatus.working, start: '08:0$i'),
      ];
      final store = MemorySessionStore();
      await _pump(tester, FakeDashboardApi()..answer = dashboardWith(people: many), store: store);

      expect(inTimeline('Person 6'), findsOneWidget);
      expect(inTimeline('Person 7'), findsNothing);
      await tester.ensureVisible(inTimeline('See all 9'));
      await tester.pump();
      await tester.tap(inTimeline('See all 9'));
      await tester.pump();
      expect(inTimeline('Person 8'), findsOneWidget);

      final fold = find.descendant(of: find.byType(DashboardTimelineCard), matching: find.byTooltip('Fold'));
      await tester.ensureVisible(fold);
      await tester.pump();
      await tester.tap(fold);
      await tester.pump();
      expect(inTimeline('Person 0'), findsNothing);
      expect(store.read('jitan.dashboard.folded.timeline'), 'true');

      await tester.pumpWidget(const SizedBox());
      await _pump(tester, FakeDashboardApi()..answer = dashboardWith(people: many), store: store);
      expect(inTimeline('Person 0'), findsNothing, reason: 'still folded');
      final unfold = find.descendant(of: find.byType(DashboardTimelineCard), matching: find.byTooltip('Unfold'));
      await tester.ensureVisible(unfold);
      await tester.pump();
      await tester.tap(unfold);
      await tester.pump();
      expect(inTimeline('Person 0'), findsOneWidget);
      expect(store.read('jitan.dashboard.folded.timeline'), isNull);
    });

    testWidgets('nobody scheduled or started today: no timeline', (tester) async {
      await _pump(tester, FakeDashboardApi()..answer = dashboardWith(working: 0, finished: 0, notStarted: 0, people: const []));

      expect(find.byType(DashboardTimelineCard), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  group('over and under plan, by group, hours by project (Figma V10.3 1787:399, 1787:493)', () {
    Finder inCard(Type card, String text) => find.descendant(of: find.byType(card), matching: find.text(text));

    testWidgets('over and under plan: one diverging chart, the four most over and the four most under until See all (Figma V11)', (tester) async {
      final people = [
        ...dashboardOverUnder.take(4),
        const DashboardPeriodPerson(id: 29, firstName: 'Lars', lastName: 'Moe', code: 'LMO', registeredMinutes: 2410, plannedMinutes: 2400),
        const DashboardPeriodPerson(id: 30, firstName: 'Eva', lastName: 'Nes', code: 'ENE', registeredMinutes: 2395, plannedMinutes: 2400),
        ...dashboardOverUnder.skip(4),
      ];
      await _pump(tester, FakeDashboardApi()..answer = dashboardWith(overUnder: people));

      for (final (name, value) in [
        ('Viggo Aas', '+12 h'),
        ('Runa Brekke', '+8 h'),
        ('Sigrid Dal', '+5 h'),
        ('Tor Eng', '+25 min'),
        ('Ylva Fjell', '−10 min'),
        ('Arne Gran', '−4 h'),
        ('Brita Hov', '−6 h'),
        ('Odd Ims', '−14 h'),
      ]) {
        expect(inCard(DashboardOverUnderCard, name), findsOneWidget, reason: name);
        expect(inCard(DashboardOverUnderCard, value), findsOneWidget, reason: value);
      }
      expect(inCard(DashboardOverUnderCard, 'Lars Moe'), findsNothing);
      expect(inCard(DashboardOverUnderCard, 'Eva Nes'), findsNothing);
      expect(inCard(DashboardOverUnderCard, 'Over plan'), findsOneWidget);
      expect(inCard(DashboardOverUnderCard, 'Under plan'), findsOneWidget);
      double top(String name) => tester.getTopLeft(inCard(DashboardOverUnderCard, name)).dy;
      expect(top('Viggo Aas'), lessThan(top('Tor Eng')), reason: 'most over first');
      expect(top('Tor Eng'), lessThan(top('Ylva Fjell')), reason: 'then under plan');
      expect(top('Ylva Fjell'), lessThan(top('Odd Ims')), reason: 'most under last');
      expect(
        tester.getTopLeft(find.byType(DashboardOverUnderCard)).dy,
        greaterThan(tester.getBottomLeft(find.byType(DashboardWorkedChart)).dy),
      );

      await tester.ensureVisible(inCard(DashboardOverUnderCard, 'See all 10'));
      await tester.pump();
      await tester.tap(inCard(DashboardOverUnderCard, 'See all 10'));
      await tester.pump();
      expect(inCard(DashboardOverUnderCard, 'Lars Moe'), findsOneWidget);
      expect(inCard(DashboardOverUnderCard, '−5 min'), findsOneWidget);
      expect(inCard(DashboardOverUnderCard, 'Show fewer'), findsOneWidget);
    });

    testWidgets('over and under plan: everyone fits, no See all', (tester) async {
      await _pump(tester, FakeDashboardApi()..answer = dashboardWith());

      expect(inCard(DashboardOverUnderCard, 'Tor Eng'), findsOneWidget);
      expect(find.descendant(of: find.byType(DashboardOverUnderCard), matching: find.textContaining('See all')), findsNothing);
    });

    testWidgets('Fold keeps each card folded in this browser', (tester) async {
      final store = MemorySessionStore();
      await _pump(tester, FakeDashboardApi()..answer = dashboardWith(), store: store);

      for (final card in [DashboardOverUnderCard, DashboardProjectsCard]) {
        final fold = find.descendant(of: find.byType(card), matching: find.byTooltip('Fold'));
        await tester.ensureVisible(fold);
        await tester.pump();
        await tester.tap(fold);
        await tester.pump();
      }
      expect(inCard(DashboardOverUnderCard, 'Viggo Aas'), findsNothing);
      expect(inCard(DashboardProjectsCard, 'Havnegade'), findsNothing);
      expect(store.read('jitan.dashboard.folded.overUnder'), 'true');
      expect(store.read('jitan.dashboard.folded.projects'), 'true');
      expect(store.read('jitan.dashboard.folded.timeline'), isNull, reason: 'each card on its own');
    });

    testWidgets('by group: hours registered of planned; Company switches to companies', (tester) async {
      await _pump(tester, FakeDashboardApi()..answer = dashboardWith());

      expect(inCard(DashboardSharesCard, 'By group'), findsOneWidget);
      expect(inCard(DashboardSharesCard, 'Blue collar'), findsOneWidget);
      expect(inCard(DashboardSharesCard, '1,412 of 1,520 h'), findsOneWidget);
      expect(inCard(DashboardSharesCard, '93%'), findsNWidgets(2), reason: 'both groups at 93%');
      expect(inCard(DashboardSharesCard, 'Someone in several groups counts in each'), findsOneWidget);
      expect(find.text('Overtime'), findsNothing, reason: 'overtime has no rule (PRODUCT-CLARIFY-OVERTIME)');

      await tester.ensureVisible(inCard(DashboardSharesCard, 'Company'));
      await tester.pump();
      await tester.tap(inCard(DashboardSharesCard, 'Company'));
      await tester.pump();
      expect(inCard(DashboardSharesCard, 'By company'), findsOneWidget);
      expect(inCard(DashboardSharesCard, 'Bouwco'), findsOneWidget);
      expect(inCard(DashboardSharesCard, '385 of 377 h'), findsOneWidget);
      expect(inCard(DashboardSharesCard, '102%'), findsOneWidget, reason: 'over its plan');
      expect(inCard(DashboardSharesCard, 'Someone in several companies counts in each'), findsOneWidget);
    });

    testWidgets('by group: no switch with one company, companies alone without groups, no card with neither', (tester) async {
      await _pump(tester, FakeDashboardApi()..answer = dashboardWith(companies: [dashboardCompanies.first]));
      expect(inCard(DashboardSharesCard, 'Company'), findsNothing);
      expect(inCard(DashboardSharesCard, 'By group'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await _pump(tester, FakeDashboardApi()..answer = dashboardWith(groups: const []));
      expect(inCard(DashboardSharesCard, 'By company'), findsOneWidget);
      expect(inCard(DashboardSharesCard, 'Group'), findsNothing);

      await tester.pumpWidget(const SizedBox());
      await _pump(tester, FakeDashboardApi()..answer = dashboardWith(groups: const [], companies: [dashboardCompanies.first]));
      expect(find.byType(DashboardSharesCard), findsNothing);
    });

    testWidgets('hours by project: hours, people and travel apart; left out when nothing was worked', (tester) async {
      await _pump(tester, FakeDashboardApi()..answer = dashboardWith());

      expect(inCard(DashboardProjectsCard, 'Hours by project'), findsOneWidget);
      expect(inCard(DashboardProjectsCard, 'Travel counted apart'), findsOneWidget);
      expect(inCard(DashboardProjectsCard, '612 h'), findsOneWidget);
      expect(inCard(DashboardProjectsCard, '49%'), findsOneWidget, reason: 'its share of the projects\' hours');
      expect(inCard(DashboardProjectsCard, '1,240 h · 3 projects'), findsOneWidget);
      expect(inCard(DashboardProjectsCard, '6 people · travel 18 h'), findsOneWidget);
      expect(inCard(DashboardProjectsCard, '1 person'), findsOneWidget, reason: 'no travel, no travel note');

      await tester.pumpWidget(const SizedBox());
      await _pump(tester, FakeDashboardApi()..answer = dashboardWith(projects: const [], overUnder: const []));
      expect(find.byType(DashboardProjectsCard), findsNothing);
      expect(find.byType(DashboardOverUnderCard), findsNothing);
      expect(find.byType(DashboardSharesCard), findsOneWidget, reason: 'By group then stands alone');
      expect(tester.takeException(), isNull);
    });
  });

  group('Worked vs planned', () {
    testWidgets('a running line with its legend; travel is counted apart (D46)', (tester) async {
      await _pump(tester, FakeDashboardApi()..answer = dashboardWith(travel: 4505));

      expect(find.text('Worked'), findsOneWidget);
      expect(find.descendant(of: find.byType(DashboardWorkedChart), matching: find.text('Planned')), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp(r'^Worked vs planned: Thu 1 Oct – Wed 7 Oct$')), findsOneWidget);
      expect(find.text('75h'), findsOneWidget);
      expect(find.text('Travel, counted apart'), findsOneWidget);
    });

    testWidgets('its figures: below plan so far, travel, new people and visitors where there are any (Figma V11)', (tester) async {
      await _pump(tester, FakeDashboardApi()..answer = dashboardWith(travel: 0));
      Finder figure(String text) => find.descendant(of: find.byType(DashboardWorkedChart), matching: find.text(text));

      expect(figure('73h'), findsOneWidget, reason: '3,200h planned, 3,127h worked');
      expect(figure('Below plan so far'), findsOneWidget);
      expect(figure('Travel, counted apart'), findsNothing, reason: 'no travel');
      expect(figure('2'), findsOneWidget);
      expect(figure('New people'), findsOneWidget);
      expect(figure('Visitors'), findsNothing, reason: 'visitors are not switched on');
      expect(find.textContaining('km'), findsNothing, reason: 'the Dashboard has no distances');

      await tester.pumpWidget(const SizedBox());
      await _pump(
        tester,
        FakeDashboardApi()
          ..answer = dashboardWith(registered: 200000, visitors: const DashboardVisitors(inside: 2, today: 5, inPeriod: 84)),
      );
      expect(figure('Above plan so far'), findsOneWidget);
      expect(figure('84'), findsOneWidget);
      expect(figure('Visitors'), findsOneWidget);
    });

    testWidgets('the view switch: by day draws bars, a month\'s days add up by week', (tester) async {
      await _pump(tester, FakeDashboardApi()..answer = dashboardWith(bars: 14));
      Finder inChart(String text) => find.descendant(of: find.byType(DashboardWorkedChart), matching: find.text(text));

      expect(inChart('Cumulative'), findsOneWidget);
      expect(inChart('By day'), findsOneWidget);
      expect(inChart('By week'), findsOneWidget);
      expect(inChart('By month'), findsNothing, reason: 'two weeks are not months');
      await tester.tap(inChart('By week'));
      await tester.pump();
      expect(find.bySemanticsLabel(RegExp('^Worked vs planned:')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('one day has no line: its hours stand alone', (tester) async {
      final day = Dashboard.fromJson({
        ...dashboardWith(registered: 24720, planned: 45120).toJson(),
        'buckets': [
          DashboardHoursBucket(from: DateTime.utc(2026, 10, 31), to: DateTime.utc(2026, 10, 31), registeredMinutes: 24720, plannedMinutes: 45120).toJson(),
        ],
      });
      await _pump(tester, FakeDashboardApi()..answer = day);

      expect(find.text('412h'), findsOneWidget);
      expect(find.text('55% of the 752h planned so far'), findsOneWidget);
      expect(find.text('Worked'), findsNothing, reason: 'no line, no legend');
      expect(find.bySemanticsLabel(RegExp('^Worked vs planned:')), findsNothing);
    });

    testWidgets('nothing planned says so, and an empty period draws nothing and does not fail', (tester) async {
      await _pump(tester, FakeDashboardApi()..answer = dashboardWith(planned: 0, registered: 0, bars: 0));

      expect(find.text('Nothing was planned in this period'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the period is a heading under Today, with its picker; a custom one is named by its days', (tester) async {
      await _pump(tester, FakeDashboardApi());
      final heading = find.text('Hours, people and projects in the period you choose');
      expect(heading, findsOneWidget);
      expect(tester.getTopLeft(heading).dy, greaterThan(tester.getBottomLeft(find.byType(DashboardRightNow)).dy));
      expect(tester.getTopLeft(_periodButton).dy, greaterThan(tester.getBottomLeft(find.byType(DashboardRightNow)).dy));
      expect(tester.getBottomLeft(_periodButton).dy, lessThan(tester.getTopLeft(find.byType(DashboardWorkedChart)).dy));

      await tester.pumpWidget(const SizedBox());
      final store = MemorySessionStore()
        ..write('jitan.dashboard.period', ChosenPeriod(PeriodPreset.custom, DateTime(2026, 9, 1), DateTime(2026, 9, 5)).encode());
      await _pump(tester, FakeDashboardApi(), store: store);
      expect(find.text('1 – 5 Sep 2026'), findsWidgets);
      expect(find.descendant(of: find.byType(DashboardWorkedChart), matching: find.text('1 – 5 Sep 2026')), findsNothing);
    });

    testWidgets('across the whole width, under the period\'s heading; Needs you sits in Today above it', (tester) async {
      Rect needsCard() => tester.getRect(find.ancestor(of: find.text('Needs you'), matching: find.byType(DashboardCard)).first);
      Rect chart() => tester.getRect(find.byType(DashboardWorkedChart));

      await _pump(tester, FakeDashboardApi());
      expect(chart().width, moreOrLessEquals(tester.getRect(find.byType(DashboardRightNow)).width));
      expect(needsCard().bottom, lessThan(chart().top));
      final last = tester.getRect(find.text('Not set up yet'));
      expect(needsCard().bottom - last.bottom, lessThan(40), reason: 'no empty room under the last row');
    });
  });

  group('Needs you', () {
    Future<void> tapOn(WidgetTester tester, String text) async {
      await tester.ensureVisible(find.text(text));
      await tester.pump();
      await tester.tap(find.text(text));
      await tester.pump();
    }

    const mia = DashboardEmployee(id: 9, firstName: 'Mia', lastName: 'Holm', code: 'MHO');
    final needs = DashboardNeeds(
      resetPending: const DashboardNamed(1, [mia]),
      withoutGroupOrSchedule: const DashboardNamed(12, [mia, DashboardEmployee(id: 10, firstName: null, lastName: null, code: 'XYZ')]),
      needsScheduleSource: const DashboardNamed(1, [mia]),
      addedAfterwards: DashboardNamed(1, [
        DashboardEntry(employee: mia, date: DateTime(2026, 10, 30), boundary: RegistrationBoundary.start, time: '07:45'),
      ]),
    );

    testWidgets('five rows until HR asks for all; corrections and days to review in vermilion', (tester) async {
      await _pump(tester, FakeDashboardApi()..answer = dashboardWith(needs: needs));

      expect(find.text('36 things'), findsOneWidget, reason: 'the sum of every row\'s count');
      expect(find.text('No group or schedule'), findsOneWidget);
      expect(find.text('Several groups, schedule to choose'), findsNothing);
      expect(find.text('Added afterwards'), findsNothing);
      expect(tester.widget<Text>(find.descendant(of: find.byType(DashboardAttention), matching: find.text('2'))).style?.color, JitanColors.vermilion);
      expect(tester.widget<Text>(find.descendant(of: find.byType(DashboardAttention), matching: find.text('4'))).style?.color, JitanColors.vermilion);
      expect(tester.widget<Text>(find.descendant(of: find.byType(DashboardAttention), matching: find.text('15'))).style?.color, isNot(JitanColors.vermilion));

      await tapOn(tester, 'And 2 more');
      expect(find.text('Several groups, schedule to choose'), findsOneWidget);
      expect(find.text('Added afterwards'), findsOneWidget);
      await tapOn(tester, 'Show fewer');
      expect(find.text('Added afterwards'), findsNothing);
    });

    testWidgets('a row about people names them under itself, and says how many more', (tester) async {
      await _pump(tester, FakeDashboardApi()..answer = dashboardWith(needs: needs));

      expect(find.descendant(of: find.byType(DashboardAttention), matching: find.text('Mia Holm')), findsNothing);
      await tapOn(tester, 'No group or schedule');
      expect(find.descendant(of: find.byType(DashboardAttention), matching: find.text('Mia Holm')), findsOneWidget);
      expect(find.text('XYZ'), findsNWidgets(2), reason: 'no name: the code, twice');
      expect(find.text('And 10 more'), findsOneWidget);

      await tapOn(tester, 'No group or schedule');
      expect(find.descendant(of: find.byType(DashboardAttention), matching: find.text('Mia Holm')), findsNothing);
    });

    testWidgets('nothing waits: no card, and the chart takes the whole width', (tester) async {
      await _pump(tester, FakeDashboardApi()..answer = dashboardWith(toReview: 0, corrections: 0, employeesSetUp: 124));

      expect(find.text('Needs you'), findsNothing);
      expect(find.textContaining(' thing'), findsNothing);
      final chart = tester.getRect(find.byType(DashboardWorkedChart));
      final today = tester.getRect(find.byType(DashboardRightNow));
      expect(chart.width, moreOrLessEquals(today.width));
      expect(tester.takeException(), isNull);
    });

    testWidgets('nothing waits but birthdays: they take the whole width alone', (tester) async {
      final api = FakeDashboardApi()
        ..answer = dashboardWith(
          toReview: 0,
          corrections: 0,
          employeesSetUp: 124,
          birthdays: [DashboardBirthday(id: 1, firstName: 'Hanne', lastName: 'Claes', code: 'HCL', date: DateTime(2026, 11, 2))],
        );
      await _pump(tester, api);

      expect(find.text('Needs you'), findsNothing);
      final birthdays = tester.getRect(find.ancestor(of: find.text('Birthdays, next 7 days'), matching: find.byType(DashboardCard)).first);
      expect(birthdays.width, moreOrLessEquals(tester.getRect(find.byType(DashboardRightNow)).width));
    });

    testWidgets('rows with nothing to do are left out', (tester) async {
      await _pump(tester, FakeDashboardApi()..answer = dashboardWith(toReview: 0, employeesSetUp: 124));

      expect(find.text('Corrections waiting'), findsOneWidget);
      expect(find.text('Days to review'), findsNothing);
      expect(find.text('2 things'), findsOneWidget, reason: 'two corrections');
    });

    testWidgets('Jitan’s setup not finished: one more row (Figma 1577:2), and only then', (tester) async {
      final clear = dashboardWith(toReview: 0, corrections: 0, employeesSetUp: 124);
      final api = FakeDashboardApi()..answer = Dashboard.fromJson(clear.toJson()..['setupFinished'] = false);

      await _pump(tester, api);

      expect(find.text('Jitan’s setup isn’t finished'), findsOneWidget);
      expect(find.text('Ask IT'), findsOneWidget);
      expect(find.text('1 thing'), findsOneWidget);
      expect(clear.setupFinished, isTrue, reason: 'finished unless the server says otherwise');
    });
  });

  group('birthdays (Figma V11 1799:2)', () {
    final birthdays = [
      DashboardBirthday(id: 1, firstName: 'Hanne', lastName: 'Claes', code: 'HCL', date: DateTime(2026, 10, 31)),
      DashboardBirthday(id: 7, firstName: 'Kevin', lastName: 'De Vos', code: 'KDV', date: DateTime(2026, 11, 3)),
      DashboardBirthday(id: 8, firstName: 'Sofie', lastName: 'Claeys', code: 'SCL', date: DateTime(2026, 11, 5)),
    ];

    testWidgets('the next 7 days\' birthdays, two until HR asks for all, beside Needs you', (tester) async {
      await _pump(tester, FakeDashboardApi()..answer = dashboardWith(birthdays: birthdays));

      expect(find.text('Birthdays, next 7 days'), findsOneWidget);
      expect(find.text('Hanne Claes \u{1F382}'), findsOneWidget);
      expect(find.text('Tue 3 Nov'), findsOneWidget);
      expect(find.text('Thu 5 Nov'), findsNothing);
      Rect card(String title) =>
          tester.getRect(find.ancestor(of: find.text(title), matching: find.byType(DashboardCard)).first);
      expect(card('Birthdays, next 7 days').left, greaterThan(card('Needs you').right));
      expect(card('Birthdays, next 7 days').top, moreOrLessEquals(card('Needs you').top));
      await tester.ensureVisible(find.text('See all 3'));
      await tester.pump();

      await tester.tap(find.text('See all 3'));
      await tester.pump();
      expect(find.text('Thu 5 Nov'), findsOneWidget);
      await tester.tap(find.text('Show fewer'));
      await tester.pump();
      expect(find.text('Thu 5 Nov'), findsNothing);
    });

    testWidgets('no card when nobody has a birthday this week', (tester) async {
      await _pump(tester, FakeDashboardApi());
      expect(find.text('Birthdays, next 7 days'), findsNothing);
    });
  });

  testWidgets('a failure offers a retry that loads again', (tester) async {
    final api = FakeDashboardApi()..fail = const ApiClientException.network('offline');

    await _pump(tester, api);

    api.fail = null;
    await tester.tap(find.text('The dashboard could not be loaded. Try again →'));
    await tester.pump();
    await tester.pump();

    expect(find.text('Needs you'), findsOneWidget);
  });

  group('picker', () {
    testWidgets('nothing changes until Apply', (tester) async {
      final api = FakeDashboardApi();
      await _pump(tester, api);

      await _openPicker(tester);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Last month'));
      await tester.pump();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      expect(api.calls, hasLength(1));
      expect(find.text('25 – 31 Oct 2026'), findsOneWidget);
    });

    testWidgets('Apply loads the shortcut and this browser remembers it', (tester) async {
      final api = FakeDashboardApi();
      final store = MemorySessionStore();
      await _pump(tester, api, store: store);

      await _openPicker(tester);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Last month'));
      await tester.pump();
      await tester.tap(find.text('Apply'));
      await tester.pumpAndSettle();

      expect(api.calls.last, (DateTime(2026, 9), DateTime(2026, 9, 30)));
      expect(find.text('1 – 30 Sep 2026'), findsOneWidget);
      expect(store.values.values, ['lastMonth']);
    });

    testWidgets('two clicks choose a custom period, in either order', (tester) async {
      final api = FakeDashboardApi();
      await _pump(tester, api);

      await _openPicker(tester);
      await tester.pumpAndSettle();
      await tester.tap(find.text('20').last);
      await tester.pump();
      await tester.tap(find.text('12').last);
      await tester.pump();
      await tester.tap(find.text('Apply'));
      await tester.pumpAndSettle();

      expect(api.calls.last, (DateTime(2026, 10, 12), DateTime(2026, 10, 20)));
      expect(find.text('Custom'), findsOneWidget);
    });

    testWidgets('a future day cannot be clicked, nor a month after this one opened', (tester) async {
      tester.view.physicalSize = const Size(1440, 1100);
      final api = FakeDashboardApi();
      await _pump(tester, api);

      await _openPicker(tester);
      await tester.pumpAndSettle();

      final next = tester.widget<IconButton>(find.widgetWithIcon(IconButton, Icons.chevron_right));
      expect(next.onPressed, isNull);
    });

    testWidgets('going back a month shows it', (tester) async {
      final api = FakeDashboardApi();
      await _pump(tester, api);

      await _openPicker(tester);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Previous month'));
      await tester.pump();

      expect(find.text('August 2026'), findsOneWidget);
      expect(find.text('September 2026'), findsOneWidget);
    });

    testWidgets('a date typed any way is read on Enter: tidied, shown in the calendar and counted', (tester) async {
      final api = FakeDashboardApi();
      await _pump(tester, api);
      await _openPicker(tester);
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField).first, '5/1');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();

      expect(tester.widget<TextField>(find.byType(TextField).first).controller!.text, '5 Jan 2026');
      expect(find.text('January 2026'), findsOneWidget, reason: 'the calendar went to the start');
      expect(find.textContaining('300 days', findRichText: true), findsOneWidget);

      await tester.tap(find.text('Apply'));
      await tester.pumpAndSettle();
      expect(api.calls.last, (DateTime(2026, 1, 5), DateTime(2026, 10, 31)));
    });

    testWidgets('a date that can’t be read says how to type one; a day to come says so', (tester) async {
      await _pump(tester, FakeDashboardApi());
      await _openPicker(tester);
      await tester.pumpAndSettle();
      expect(find.byType(JitanInfoIcon), findsOneWidget, reason: 'how to use the fields, behind the ⓘ');
      expect(find.textContaining('·  7 days', findRichText: true), findsOneWidget);

      await tester.enterText(find.byType(TextField).first, 'someday');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      expect(find.text('Type a date like 5 Jan 2026 or 5/1/2026.'), findsOneWidget);
      expect(find.textContaining('·  7 days', findRichText: true), findsNothing, reason: 'the reason stands where the period was');
      expect(tester.widget<JitanPrimaryButton>(find.byType(JitanPrimaryButton)).onPressed, isNull);

      await tester.enterText(find.byType(TextField).last, '1 Nov 2026');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      expect(find.text('A period can’t go past today.'), findsOneWidget);
    });

    testWidgets('a month’s name opens the chooser: any month in one click, none to come', (tester) async {
      await _pump(tester, FakeDashboardApi());
      await _openPicker(tester);
      await tester.pumpAndSettle();

      await tester.tap(find.text('October 2026'));
      await tester.pump();
      expect(tester.widget<IconButton>(find.widgetWithIcon(IconButton, Icons.chevron_right).last).onPressed, isNull, reason: 'no next year');
      // It lies over the whole month, so no day shows half under its edge.
      final boxes = find.ancestor(of: find.text('Jan'), matching: find.byType(DecoratedBox));
      final months = [for (final grid in find.byType(JitanMonthGrid).evaluate()) tester.getRect(find.byWidget(grid.widget))];
      expect([for (final box in boxes.evaluate()) tester.getRect(find.byWidget(box.widget))], contains(isIn(months)));
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Jan'));
      await tester.pump();

      expect(find.text('January 2026'), findsOneWidget);
      expect(find.text('December 2025'), findsOneWidget);
      expect(find.text('Jan'), findsNothing, reason: 'the chooser closed');
    });

    testWidgets('each side keeps its own month: Jan 2025 on the left, Dec 2025 on the right', (tester) async {
      await _pump(tester, FakeDashboardApi());
      await _openPicker(tester);
      await tester.pumpAndSettle();

      Future<void> choose(String shown, String month, {int yearsBack = 1}) async {
        await tester.tap(find.text(shown));
        await tester.pump();
        for (var i = 0; i < yearsBack; i++) {
          await tester.tap(find.byTooltip('Previous year'));
          await tester.pump();
        }
        await tester.tap(find.text(month));
        await tester.pump();
      }

      await choose('September 2026', 'Jan');
      expect(find.text('January 2025'), findsOneWidget);
      expect(find.text('October 2026'), findsOneWidget, reason: 'the right side stayed');

      await choose('October 2026', 'Dec');
      expect(find.text('January 2025'), findsOneWidget, reason: 'the left side stayed');
      expect(find.text('December 2025'), findsOneWidget);

      // A period from one to the other, in two clicks.
      await tester.tap(find.text('20').first);
      await tester.pump();
      await tester.tap(find.text('10').last);
      await tester.pump();
      expect(find.textContaining('20 Jan – 10 Dec 2025', findRichText: true), findsOneWidget);
      expect(find.text('January 2025'), findsOneWidget);
      expect(find.text('December 2025'), findsOneWidget);
    });

    testWidgets('a shortcut reached with the keyboard gets an outline, not the fill of the chosen one', (tester) async {
      await _pump(tester, FakeDashboardApi());
      await _openPicker(tester);
      await tester.pumpAndSettle();

      Material row(String name) =>
          tester.widget<Material>(find.ancestor(of: find.text(name), matching: find.byType(Material)).first);
      BorderSide side(String name) => (row(name).shape! as RoundedRectangleBorder).side;
      expect(side('Yesterday'), BorderSide.none);

      FocusManager.instance.highlightStrategy = FocusHighlightStrategy.alwaysTraditional;
      addTearDown(() => FocusManager.instance.highlightStrategy = FocusHighlightStrategy.automatic);
      Focus.of(tester.element(find.text('Yesterday'))).requestFocus();
      await tester.pump();

      expect(side('Yesterday').color, JitanColors.ink);
      expect(row('Yesterday').color, Colors.transparent, reason: 'not filled like the chosen shortcut');
      expect((tester.widget<Material>(find.ancestor(of: find.text('Last 7 days').last, matching: find.byType(Material)).first).shape! as RoundedRectangleBorder).side, BorderSide.none);
    });

    testWidgets('after a click on End or Start, a day changes only that end', (tester) async {
      final api = FakeDashboardApi();
      await _pump(tester, api);
      await _openPicker(tester);
      await tester.pumpAndSettle();

      await tester.tap(find.byType(TextField).last);
      await tester.pump();
      await tester.tap(find.text('28').last);
      await tester.pump();
      expect(find.textContaining('4 days', findRichText: true), findsOneWidget, reason: '25 – 28 October');

      await tester.tap(find.byType(TextField).first);
      await tester.pump();
      await tester.tap(find.text('20').last);
      await tester.pump();
      await tester.tap(find.text('Apply'));
      await tester.pumpAndSettle();

      expect(api.calls.last, (DateTime(2026, 10, 20), DateTime(2026, 10, 28)));
    });

    testWidgets('dates are read however they are typed, day first', (tester) async {
      late BuildContext context;
      await tester.pumpWidget(
        TranslationScope(
          translations: Translations.english(),
          child: Builder(
            builder: (c) {
              context = c;
              return const SizedBox();
            },
          ),
        ),
      );
      DateTime? read(String text) => PeriodText.parseDate(context, text, today: DateTime(2026, 10, 31));

      for (final text in ['5 Jan 2026', '5 jan 2026', '5 january 2026', 'Jan 5, 2026', '5/1/2026', '05-01-2026', '5.1.26', '2026-01-05', '5/1', '5 jan']) {
        expect(read(text), DateTime(2026, 1, 5), reason: text);
      }
      expect(read('5 dec'), DateTime(2025, 12, 5), reason: 'without a year: the latest such day up to today');
      for (final text in ['', 'someday', '31/2/2026', '5/13/2026', '5 jan 202', '5', '1 2 3 4', 'jan feb 2026']) {
        expect(read(text), isNull, reason: text);
      }
    });

    testWidgets('a typed date that is not a date stops Apply', (tester) async {
      final api = FakeDashboardApi();
      await _pump(tester, api);

      await _openPicker(tester);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'someday');
      await tester.pump();

      expect(tester.widget<JitanPrimaryButton>(find.byType(JitanPrimaryButton)).onPressed, isNull);

      await tester.enterText(find.byType(TextField).first, '1 Oct 2026');
      await tester.pump();
      await tester.tap(find.text('Apply'));
      await tester.pumpAndSettle();

      expect(api.calls.last, (DateTime(2026, 10, 1), DateTime(2026, 10, 31)));
    });
  });

  group('each row opens what it counted', () {
    Future<List<Uri>> openAt(
      WidgetTester tester,
      Finder target, {
      FakeDashboardApi? api,
      bool unfold = false,
      Offset? at,
      bool scroll = false,
      SessionStore? store,
    }) async {
      final opened = <Uri>[];
      tester.view.physicalSize = const Size(1440, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final router = GoRouter(
        initialLocation: '/dashboard',
        routes: [
          GoRoute(
            path: '/dashboard',
            builder: (_, _) => Scaffold(
              body: DashboardScreen(api: api ?? FakeDashboardApi(), store: store ?? MemorySessionStore(), today: () => _today),
            ),
          ),
          for (final path in ['/time-records', '/employees', '/reports'])
            GoRoute(
              path: path,
              builder: (_, state) {
                opened.add(state.uri);
                return const SizedBox();
              },
            ),
        ],
      );
      await tester.pumpWidget(
        TranslationScope(
          translations: Translations.english(),
          child: MaterialApp.router(theme: JitanTheme.web(), routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();
      if (unfold) {
        await tester.tap(find.textContaining('See all'));
        await tester.pumpAndSettle();
      }
      if (scroll) {
        await tester.ensureVisible(target.first);
        await tester.pumpAndSettle();
      }
      if (at != null) {
        await tester.tapAt(tester.getTopLeft(target.first) + at);
      } else {
        await tester.tap(target.first);
      }
      await tester.pumpAndSettle();
      return opened;
    }

    Future<List<Uri>> open(WidgetTester tester, String row) => openAt(tester, find.text(row));

    testWidgets('corrections: Time records waiting for HR, the last 62 days the server counts', (tester) async {
      final uri = (await open(tester, 'Corrections waiting')).single;
      expect(uri.path, '/time-records');
      expect(uri.queryParameters, {'status': 'pending_review', 'from': '2026-08-31', 'to': '2026-10-31'});
    });

    testWidgets('days to review: Time records to review, in the Dashboard’s period', (tester) async {
      final uri = (await open(tester, 'Days to review')).single;
      expect(uri.queryParameters, {'status': 'to_review', 'from': '2026-10-25', 'to': '2026-10-31'});
    });

    testWidgets('not set up: Employees filtered on it', (tester) async {
      expect((await open(tester, 'Not set up yet')).single.toString(), '/employees?status=not_set_up');
    });

    testWidgets('the ring: working opens today’s Time records with that status', (tester) async {
      expect((await open(tester, 'Working')).single.queryParameters, {'status': 'working', 'from': '2026-10-31', 'to': '2026-10-31'});
    });

    testWidgets('the ring: finished', (tester) async {
      expect((await open(tester, 'Finished')).single.queryParameters['status'], 'finished');
    });

    testWidgets('the ring: not started', (tester) async {
      expect((await openAt(tester, find.descendant(of: find.byType(DashboardRightNow), matching: find.text('Not started')))).single.queryParameters, {'status': 'not_started', 'from': '2026-10-31', 'to': '2026-10-31'});
    });

    testWidgets('a line under the ring opens today in Time records', (tester) async {
      final api = FakeDashboardApi()..answer = dashboardWith(dayPart: DashboardDayPart.evening);
      final uri = (await openAt(tester, find.text('1 started late'), api: api)).single;
      expect(uri.path, '/time-records');
      expect(uri.queryParameters, {'from': '2026-10-31', 'to': '2026-10-31'});
    });

    testWidgets('a person of today opens their day in Time records', (tester) async {
      final uri = (await openAt(tester, find.descendant(of: find.byType(DashboardRightNow), matching: find.text('Nicolas Lambert')))).single;
      expect(uri.path, '/time-records');
      expect(uri.queryParameters, {'from': '2026-10-31', 'to': '2026-10-31', 'search': 'NLA'});
    });

    testWidgets('a row of the timeline opens their day in Time records', (tester) async {
      final row = find.descendant(of: find.byType(DashboardTimelineCard), matching: find.text('Hanne Claes'));
      final uri = (await openAt(tester, row, scroll: true)).single;
      expect(uri.queryParameters, {'from': '2026-10-31', 'to': '2026-10-31', 'search': 'HCL'});
    });

    testWidgets('a person over or under plan opens their days of the period in Time records', (tester) async {
      final row = find.descendant(of: find.byType(DashboardOverUnderCard), matching: find.text('Viggo Aas'));
      final uri = (await openAt(tester, row, scroll: true)).single;
      expect(uri.path, '/time-records');
      expect(uri.queryParameters, {'from': '2026-10-25', 'to': '2026-10-31', 'search': 'JNY'});
    });

    testWidgets('a project opens its report in Reports, for the same period', (tester) async {
      final store = MemorySessionStore();
      final row = find.descendant(of: find.byType(DashboardProjectsCard), matching: find.text('Nordhavn school'));
      final uri = (await openAt(tester, row, scroll: true, store: store)).single;
      expect(uri.toString(), '/reports?project=32');
      final handed = ChosenPeriod.decode(store.read('jitan.reports.period'), _today, byDefault: PeriodPreset.thisMonth);
      expect((handed.from, handed.to), (DateTime(2026, 10, 25), DateTime(2026, 10, 31)));
    });

    testWidgets('See all in Time records opens today', (tester) async {
      final people = [
        for (var i = 0; i < 5; i++)
          DashboardPerson(id: i, firstName: 'P', lastName: '$i', code: 'P$i', status: DashboardPersonStatus.notStarted, startPassed: true),
      ];
      final api = FakeDashboardApi()..answer = dashboardWith(people: people);
      final uri = (await openAt(tester, find.text('See all in Time records'), api: api)).single;
      expect(uri.queryParameters, {'from': '2026-10-31', 'to': '2026-10-31'});
    });

    testWidgets('a day of the line opens it in Time records', (tester) async {
      final chart = find.bySemanticsLabel(RegExp('^Worked vs planned:'));
      final uri = (await openAt(tester, chart, at: const Offset(54, 40), scroll: true)).single;
      expect(uri.path, '/time-records');
      expect(uri.queryParameters, {'from': '2026-10-01', 'to': '2026-10-01'});
    });

    testWidgets('a named employee opens in Employees', (tester) async {
      const needs = DashboardNeeds(
        withoutGroupOrSchedule: DashboardNamed(1, [DashboardEmployee(id: 9, firstName: 'Mia', lastName: 'Holm', code: 'MHO')]),
      );
      final api = FakeDashboardApi()..answer = dashboardWith(needs: needs);
      final opened = <Uri>[];
      opened.addAll(await openAt(tester, find.text('No group or schedule'), api: api));
      expect(opened, isEmpty, reason: 'the row opens its names');
      await tester.tap(find.text('Mia Holm'));
      await tester.pumpAndSettle();
      expect(find.text('Mia Holm'), findsNothing, reason: 'left the Dashboard');
    });

    testWidgets('a time added afterwards opens that day of theirs in Time records', (tester) async {
      final needs = DashboardNeeds(
        addedAfterwards: DashboardNamed(1, [
          DashboardEntry(
            employee: const DashboardEmployee(id: 9, firstName: 'Mia', lastName: 'Holm', code: 'MHO'),
            date: DateTime(2026, 10, 30),
            boundary: RegistrationBoundary.finish,
            time: '17:10',
          ),
        ]),
      );
      final api = FakeDashboardApi()..answer = dashboardWith(needs: needs);
      await openAt(tester, find.text('Added afterwards'), api: api);
      expect(find.text('Fri 30 Oct · finish 17:10'), findsOneWidget);
    });
  });

  group('V11: the three levels, filters and the company (Figma 1799:2)', () {
    Finder inCard(Type card, String text) => find.descendant(of: find.byType(card), matching: find.text(text));

    testWidgets('Today, then the period, then the company', (tester) async {
      await _pump(tester, FakeDashboardApi()..answer = dashboardWith(birthdays: [
        DashboardBirthday(id: 1, firstName: 'Hanne', lastName: 'Claes', code: 'HCL', date: DateTime(2026, 11, 2)),
      ]));
      double top(Finder f) => tester.getTopLeft(f.first).dy;

      final order = [
        find.text('Today'),
        find.byType(DashboardRightNow),
        find.byType(DashboardTimelineCard),
        find.byType(DashboardAttention),
        _periodButton,
        find.byType(DashboardWorkedChart),
        find.byType(DashboardOverUnderCard),
        find.byType(DashboardProjectsCard),
        find.text('The company'),
        find.byType(DashboardCompanyCard),
      ];
      for (var i = 1; i < order.length; i++) {
        expect(top(order[i]), greaterThan(top(order[i - 1])), reason: '${order[i]} after ${order[i - 1]}');
      }
      expect(find.text('As it is now, whatever period is chosen'), findsOneWidget);
      expect(top(find.byType(DashboardSharesCard)), moreOrLessEquals(top(find.byType(DashboardOverUnderCard))));
      expect(top(find.byType(DashboardWhereCard)), moreOrLessEquals(top(find.byType(DashboardProjectsCard))));
      expect(top(find.byType(DashboardChangesCard)), moreOrLessEquals(top(find.byType(DashboardCompanyCard))));
      expect(tester.takeException(), isNull);
    });

    testWidgets('where hours were worked: on projects and not on a project, travel apart', (tester) async {
      await _pump(tester, FakeDashboardApi()..answer = dashboardWith());

      expect(inCard(DashboardWhereCard, 'Where hours were worked'), findsOneWidget);
      expect(inCard(DashboardWhereCard, 'On projects'), findsOneWidget);
      expect(inCard(DashboardWhereCard, '1,240h'), findsOneWidget);
      expect(inCard(DashboardWhereCard, '40%'), findsOneWidget);
      expect(inCard(DashboardWhereCard, 'Not on a project'), findsOneWidget);
      expect(inCard(DashboardWhereCard, '1,887h'), findsOneWidget);
      expect(inCard(DashboardWhereCard, '60%'), findsOneWidget);
      expect(inCard(DashboardWhereCard, 'Travel counted apart'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await _pump(tester, FakeDashboardApi()..answer = dashboardWith(projects: const []));
      expect(find.byType(DashboardWhereCard), findsNothing, reason: 'no project hours, nothing to split');
    });

    testWidgets('around the company: people, places and tablets as they are now; visitors only where they exist', (tester) async {
      await _pump(tester, FakeDashboardApi()..answer = dashboardWith());
      Finder company(String text) => inCard(DashboardCompanyCard, text);

      expect(company('Around the company'), findsOneWidget);
      for (final (name, value) in [('Employees', '124'), ('Set up', '109'), ('Inactive', '3'), ('Workplaces', '4'), ('Project locations', '5')]) {
        expect(company(name), findsOneWidget, reason: name);
        expect(company(value), findsOneWidget, reason: value);
      }
      expect(company('Main entrance'), findsOneWidget);
      expect(company('64 today'), findsOneWidget);
      expect(find.descendant(of: find.byType(DashboardCompanyCard), matching: find.textContaining('Seen ')), findsOneWidget);
      expect(company('Workshop'), findsOneWidget);
      expect(company('None today'), findsOneWidget, reason: 'never seen: nothing said about when');
      expect(company('Inside now'), findsNothing);

      await tester.pumpWidget(const SizedBox());
      await _pump(
        tester,
        FakeDashboardApi()..answer = dashboardWith(inactiveEmployees: 0, visitors: const DashboardVisitors(inside: 2, today: 7, inPeriod: 84)),
      );
      expect(company('Inactive'), findsNothing);
      expect(company('Inside now'), findsOneWidget);
      expect(company('2'), findsOneWidget);
      expect(company('7'), findsOneWidget);
    });

    testWidgets('recent changes: in words, newest first; a change Jitan cannot word is left out', (tester) async {
      await _pump(tester, FakeDashboardApi()..answer = dashboardWith());
      Finder change(String text) => inCard(DashboardChangesCard, text);

      expect(change('Recent changes'), findsOneWidget);
      expect(change('By HR and Admin'), findsOneWidget);
      expect(change('Hanne Claes added Odd Ims'), findsOneWidget);
      expect(change('Today 08:40'), findsOneWidget);
      expect(change('Hanne Claes changed the schedule of Blue collar'), findsOneWidget);
      expect(change('Yesterday 15:10'), findsOneWidget);
      expect(find.descendant(of: find.byType(DashboardChangesCard), matching: find.textContaining('something')), findsNothing);
      expect(
        tester.getTopLeft(change('Hanne Claes added Odd Ims')).dy,
        lessThan(tester.getTopLeft(change('Hanne Claes changed the schedule of Blue collar')).dy),
      );

      await tester.pumpWidget(const SizedBox());
      await _pump(tester, FakeDashboardApi()..answer = dashboardWith(changes: const []));
      expect(find.byType(DashboardChangesCard), findsNothing);
      expect(
        tester.getRect(find.byType(DashboardCompanyCard)).width,
        moreOrLessEquals(tester.getRect(find.byType(DashboardRightNow)).width),
        reason: 'the company card then takes the width',
      );
    });

    testWidgets('every kind of change the server sends has its sentence', (tester) async {
      final english = Translations.english();
      for (final key in AdminTextKeys.dashboardChangeSentences.values) {
        expect(english.t(key), isNot(key), reason: key);
      }
      expect(AdminTextKeys.dashboardChangeSentences, hasLength(34), reason: 'DashboardChanges.kinds on the server');
    });

    testWidgets('the timeline\'s filters: a group, a status; All clears; nobody matching says so', (tester) async {
      const people = [
        DashboardPerson(id: 1, firstName: 'Ane', lastName: 'Berg', code: 'ABE', status: DashboardPersonStatus.working, start: '07:00', groups: ['Blue collar']),
        DashboardPerson(id: 2, firstName: 'Bo', lastName: 'Dahl', code: 'BDA', status: DashboardPersonStatus.finished, start: '07:00', finish: '08:00', groups: ['White collar']),
      ];
      await _pump(tester, FakeDashboardApi()..answer = dashboardWith(people: people));
      Finder row(String name) => find.descendant(of: find.byType(DashboardTimelineCard), matching: find.text(name));
      Future<void> choose(String filter, String option) async {
        await tester.tap(find.bySemanticsLabel(RegExp('^$filter: ')));
        await tester.pumpAndSettle();
        await tester.tap(find.text(option).last);
        await tester.pumpAndSettle();
      }

      expect(find.bySemanticsLabel('Group: All'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('^Project: ')), findsNothing, reason: 'no project today');
      await choose('Group', 'White collar');
      expect(row('Ane Berg'), findsNothing);
      expect(row('Bo Dahl'), findsOneWidget);
      await choose('Status', 'Working');
      expect(row('Bo Dahl'), findsNothing);
      expect(find.text('Nobody matches these filters.'), findsOneWidget);
      await choose('Group', 'All');
      expect(row('Ane Berg'), findsOneWidget);
    });
  });

  group('timeline filter', () {
    const onProject = DashboardPerson(
      id: 1,
      firstName: 'A',
      lastName: 'B',
      code: 'AB',
      status: DashboardPersonStatus.working,
      groups: ['Blue collar'],
      segments: [
        DashboardSegment(from: '07:00', to: '09:00', kind: DashboardSegmentKind.work, place: 'Workshop'),
        DashboardSegment(from: '09:00', to: '09:20', kind: DashboardSegmentKind.travel, place: 'Havnegade'),
        DashboardSegment(from: '09:20', kind: DashboardSegmentKind.work, place: 'Havnegade', project: true),
      ],
    );
    const notIn = DashboardPerson(id: 2, firstName: 'C', lastName: 'D', code: 'CD', status: DashboardPersonStatus.notStarted, startPassed: true);

    test('projects and places from the day\'s work, never from a trip', () {
      expect(DashboardTimelineFilter.projectsOf(onProject), {'Havnegade'});
      expect(DashboardTimelineFilter.placesOf(onProject), {'Workshop'});
      final choices = DashboardTimelineFilter.choicesOf([onProject, notIn]);
      expect(choices.groups, ['Blue collar']);
      expect(choices.statuses, [DashboardDayStatus.notIn, DashboardDayStatus.working]);
    });

    test('every filter must match; none matches everyone', () {
      const all = DashboardTimelineFilter();
      expect(all.matches(notIn), isTrue);
      expect(all.withProject('Havnegade').matches(onProject), isTrue);
      expect(all.withPlace('Havnegade').matches(onProject), isFalse, reason: 'a project is not a place');
      expect(all.withGroup('Blue collar').withStatus(DashboardDayStatus.notIn).matches(onProject), isFalse);
      expect(all.withStatus(DashboardDayStatus.notIn).matches(notIn), isTrue);
    });
  });

  group('chart views', () {
    DashboardHoursBucket day(int d) =>
        DashboardHoursBucket(from: DateTime.utc(2026, 10, d), to: DateTime.utc(2026, 10, d), registeredMinutes: 60, plannedMinutes: 120);

    test('days give by week once there are several weeks; one month is not a view', () {
      final days = [for (var d = 1; d <= 14; d++) day(d)];
      expect(DashboardChartViews.of(DashboardBucketSize.day, days), [
        DashboardChartView.cumulative,
        DashboardChartView.byDay,
        DashboardChartView.byWeek,
      ]);
      expect(DashboardChartViews.of(DashboardBucketSize.day, [day(1)]), isEmpty);
    });

    test('a week adds up its days, Monday to Sunday', () {
      final weeks = DashboardChartViews.regroup([for (var d = 1; d <= 14; d++) day(d)], DashboardChartView.byWeek);
      expect([for (final w in weeks) w.from.day], [1, 5, 12]);
      expect([for (final w in weeks) w.to.day], [4, 11, 14]);
      expect(weeks[1].registeredMinutes, 7 * 60);
      expect(weeks[1].plannedMinutes, 7 * 120);
    });
  });

  group('Customise (Figma 1801:2)', () {
    Future<void> openCustomise(WidgetTester tester) async {
      await tester.tap(find.text('Customise'));
      await tester.pumpAndSettle();
    }

    Finder toggleOf(String card) => find.descendant(
      of: find.ancestor(of: find.text(card).last, matching: find.byType(MergeSemantics)).first,
      matching: find.byType(JitanToggle),
    );

    testWidgets('every card under its level; Right now always shown', (tester) async {
      await _pump(tester, FakeDashboardApi());
      await openCustomise(tester);

      final panel = find.byType(DashboardCustomisePanel);
      expect(find.text('Customise the Dashboard'), findsOneWidget);
      expect(find.text('Choose the cards you see. Kept in this browser.'), findsOneWidget);
      for (final name in [
        'Today', 'Right now', 'Today’s timeline', 'Needs you', 'Birthdays, next 7 days',
        'The period', 'Worked vs planned', 'Over and under plan', 'By group', 'Hours by project', 'Where hours were worked',
        'The company', 'Around the company', 'Recent changes',
      ]) {
        expect(find.descendant(of: panel, matching: find.text(name)), findsOneWidget, reason: name);
      }
      expect(find.text('Always shown'), findsOneWidget);
      expect(find.text('Shown when something waits'), findsOneWidget);
      expect(tester.widget<JitanToggle>(toggleOf('Right now')).onChanged, isNull, reason: 'it can\'t be switched off');
      expect(find.descendant(of: panel, matching: find.byIcon(Icons.drag_indicator)), findsNothing, reason: 'nothing to drag');
    });

    testWidgets('a card switched off leaves the page at once, its neighbour takes the width, and this browser keeps it', (tester) async {
      final store = MemorySessionStore();
      await _pump(tester, FakeDashboardApi(), store: store);
      await openCustomise(tester);

      await tester.tap(toggleOf('Recent changes'));
      await tester.pumpAndSettle();
      expect(find.byType(DashboardChangesCard), findsNothing);
      expect(store.read('jitan.dashboard.hidden'), 'changes');
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      expect(find.byType(DashboardCustomisePanel), findsNothing);
      expect(
        tester.getRect(find.byType(DashboardCompanyCard)).width,
        moreOrLessEquals(tester.getRect(find.byType(DashboardRightNow)).width),
      );

      await tester.pumpWidget(const SizedBox());
      await _pump(tester, FakeDashboardApi(), store: store);
      expect(find.byType(DashboardChangesCard), findsNothing, reason: 'still off in this browser');
      expect(find.byType(DashboardCompanyCard), findsOneWidget);
    });

    testWidgets('a level with every card off loses its heading; Restore default brings everything back', (tester) async {
      final store = MemorySessionStore()..write('jitan.dashboard.hidden', 'company,changes,somethingOld');
      await _pump(tester, FakeDashboardApi(), store: store);

      expect(find.text('The company'), findsNothing);
      expect(find.byType(DashboardCompanyCard), findsNothing);
      await openCustomise(tester);
      await tester.tap(find.text('Restore default'));
      await tester.pumpAndSettle();
      expect(store.read('jitan.dashboard.hidden'), isNull);
      expect(tester.widget<JitanToggle>(toggleOf('Around the company')).value, isTrue);
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      expect(find.text('The company'), findsOneWidget);
      expect(find.byType(DashboardChangesCard), findsOneWidget);
    });

    testWidgets('the whole period switched off: no period heading, no picker', (tester) async {
      final store = MemorySessionStore()..write('jitan.dashboard.hidden', 'worked,overUnder,shares,projects,where');
      await _pump(tester, FakeDashboardApi(), store: store);

      expect(_periodButton, findsNothing);
      expect(find.byType(DashboardWorkedChart), findsNothing);
      expect(find.byType(DashboardRightNow), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
