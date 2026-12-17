import 'package:admin_web/src/period/chosen_period.dart';
import 'package:admin_web/src/period/period_text.dart';
import 'package:admin_web/src/dashboard/dashboard_screen.dart';
import 'package:admin_web/src/period/period_button.dart';
import 'package:admin_web/src/dashboard/dashboard_card.dart';
import 'package:admin_web/src/dashboard/dashboard_right_now.dart';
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

  testWidgets('opens on the last 7 days: Today, Worked vs planned and what needs you (Figma V10.2 1782:2)', (tester) async {
    final api = FakeDashboardApi();

    await _pump(tester, api);

    expect(api.calls, [(DateTime(2026, 10, 25), DateTime(2026, 10, 31))]);
    expect(find.text('Good morning, Hanne'), findsOneWidget);
    expect(find.text('Saturday 31 October'), findsOneWidget);
    expect(find.text('Last 7 days'), findsWidgets);
    expect(find.text('25 – 31 Oct 2026'), findsOneWidget);
    expect(find.text('Today'), findsOneWidget);
    expect(find.text('Live'), findsOneWidget);
    expect(find.text('120'), findsOneWidget, reason: 'everyone scheduled, in the ring');
    expect(find.text('scheduled'), findsOneWidget);
    for (final (label, n) in [('Working', '98'), ('Finished', '8'), ('Not started', '14')]) {
      expect(find.text(label), findsOneWidget, reason: label);
      expect(find.text(n), findsOneWidget, reason: n);
    }
    expect(find.text('Worked vs planned'), findsOneWidget);
    expect(find.text('3,127h'), findsOneWidget);
    expect(find.text('98% of the 3,200h planned so far'), findsOneWidget);
    expect(find.text('Needs you'), findsOneWidget);
    expect(find.text('3 things'), findsOneWidget);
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
    testWidgets('morning: who is not in yet and who started late, with what is not as planned under the ring', (tester) async {
      await _pump(tester, FakeDashboardApi());

      expect(find.text('1 not in, their start has passed'), findsOneWidget);
      expect(find.text('1 started late'), findsOneWidget);
      expect(find.text('Not in yet'), findsOneWidget);
      expect(find.text('Their start has passed'), findsOneWidget);
      expect(find.text('Nicolas Lambert'), findsOneWidget);
      expect(find.text('Start 07:30 · no registration'), findsOneWidget);
      expect(find.text('1 h 30 min'), findsOneWidget, reason: 'since their start, at 09:00');
      expect(find.text('Started late'), findsOneWidget);
      expect(find.text('1 today'), findsOneWidget);
      expect(find.text('Sofie Claeys'), findsOneWidget);
      expect(find.text('Started 08:25 · plan 08:00'), findsOneWidget);
      expect(find.text('25 min'), findsOneWidget);
      expect(find.text('Hanne Claes'), findsNothing, reason: 'on time: nothing for HR');
      expect(find.text('TDU'), findsNothing, reason: 'nothing planned, nothing passed');
    });

    testWidgets('how today\'s starts were registered runs along the bottom', (tester) async {
      await _pump(tester, FakeDashboardApi());

      expect(find.text('Registered by'), findsOneWidget);
      expect(find.text('2 tablet', findRichText: true), findsOneWidget);
      expect(find.text('1 app', findRichText: true), findsOneWidget);
      expect(find.textContaining('automatically', findRichText: true), findsNothing, reason: 'nobody, so not named');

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
      expect(find.text('Travelling since 11:40'), findsOneWidget);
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
      expect(find.text('Early finishes and travel'), findsOneWidget);
      expect(find.text('Finished 15:10 · plan 16:00'), findsOneWidget);
      expect(find.text('50 min early'), findsOneWidget);
      expect(find.text('1 finished early'), findsOneWidget);
      expect(find.text('No registration today'), findsOneWidget);
      expect(find.text('Nicolas Lambert'), findsOneWidget);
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
      expect(find.text('Their planned finish has passed'), findsOneWidget);
      expect(find.text('Started 07:30 · plan until 16:00'), findsOneWidget);
      expect(find.text('3 h'), findsOneWidget);
      expect(find.text('1 still working past their finish'), findsOneWidget);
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

      expect(find.text('Person 3'), findsOneWidget);
      expect(find.text('Person 4'), findsNothing);
      expect(find.text('6 not in, their start has passed'), findsOneWidget);
      expect(find.text('See all in Time records'), findsOneWidget);
    });
  });

  group('Worked vs planned', () {
    testWidgets('a running line with its legend; travel is counted apart (D46)', (tester) async {
      await _pump(tester, FakeDashboardApi()..answer = dashboardWith(travel: 4505));

      expect(find.text('Worked'), findsOneWidget);
      expect(find.text('Planned'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp(r'^Worked vs planned: Thu 1 Oct – Wed 7 Oct$')), findsOneWidget);
      expect(find.text('Travel 75h, counted apart'), findsOneWidget);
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

    testWidgets('a custom period is named over the line', (tester) async {
      final store = MemorySessionStore()
        ..write('jitan.dashboard.period', ChosenPeriod(PeriodPreset.custom, DateTime(2026, 9, 1), DateTime(2026, 9, 5)).encode());

      await _pump(tester, FakeDashboardApi(), store: store);

      expect(
        find.descendant(of: find.byType(DashboardWorkedChart), matching: find.text('1 – 5 Sep 2026')),
        findsOneWidget,
      );
    });

    testWidgets('beside Needs you: Needs you ends at its last row, the chart takes the side\'s height', (tester) async {
      Rect needsCard() => tester.getRect(find.ancestor(of: find.text('Needs you'), matching: find.byType(DashboardCard)).first);
      Rect chart() => tester.getRect(find.byType(DashboardWorkedChart));

      // Three rows: shorter than the chart's least height; nothing stretched.
      await _pump(tester, FakeDashboardApi());
      expect(needsCard().left, greaterThan(chart().right));
      expect(chart().top, moreOrLessEquals(needsCard().top));
      expect(needsCard().bottom, lessThan(chart().bottom));
      final last = tester.getRect(find.text('Not set up yet'));
      expect(needsCard().bottom - last.bottom, lessThan(40), reason: 'no empty room under the last row');

      // Every row and its names open: the chart grows to the side's height.
      const mia = DashboardEmployee(id: 9, firstName: 'Mia', lastName: 'Holm', code: 'MHO');
      final named = DashboardNamed(20, [for (var i = 0; i < 20; i++) mia]);
      await tester.pumpWidget(const SizedBox());
      await _pump(
        tester,
        FakeDashboardApi()..answer = dashboardWith(needs: DashboardNeeds(resetPending: named, withoutGroupOrSchedule: named)),
      );
      await tester.tap(find.text('No group or schedule'));
      await tester.pump();
      expect(chart().bottom, moreOrLessEquals(needsCard().bottom));
    });
  });

  group('Needs you', () {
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

      expect(find.text('7 things'), findsOneWidget);
      expect(find.text('No group or schedule'), findsOneWidget);
      expect(find.text('Several groups, schedule to choose'), findsNothing);
      expect(find.text('Added afterwards'), findsNothing);
      expect(tester.widget<Text>(find.text('2')).style?.color, JitanColors.vermilion);
      expect(tester.widget<Text>(find.text('4')).style?.color, JitanColors.vermilion);
      expect(tester.widget<Text>(find.text('15')).style?.color, isNot(JitanColors.vermilion));

      await tester.tap(find.text('See all 7'));
      await tester.pump();
      expect(find.text('Several groups, schedule to choose'), findsOneWidget);
      expect(find.text('Added afterwards'), findsOneWidget);
      await tester.tap(find.text('Show fewer'));
      await tester.pump();
      expect(find.text('Added afterwards'), findsNothing);
    });

    testWidgets('a row about people names them under itself, and says how many more', (tester) async {
      await _pump(tester, FakeDashboardApi()..answer = dashboardWith(needs: needs));

      expect(find.text('Mia Holm'), findsNothing);
      await tester.tap(find.text('No group or schedule'));
      await tester.pump();
      expect(find.text('Mia Holm'), findsOneWidget);
      expect(find.text('XYZ'), findsNWidgets(2), reason: 'no name: the code, twice');
      expect(find.text('And 10 more'), findsOneWidget);

      await tester.tap(find.text('No group or schedule'));
      await tester.pump();
      expect(find.text('Mia Holm'), findsNothing);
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

    testWidgets('nothing waits but birthdays: they sit beside the chart alone', (tester) async {
      final api = FakeDashboardApi()
        ..answer = dashboardWith(
          toReview: 0,
          corrections: 0,
          employeesSetUp: 124,
          birthdays: [DashboardBirthday(id: 1, firstName: 'Hanne', lastName: 'Claes', code: 'HCL', date: DateTime(2026, 11, 2))],
        );
      await _pump(tester, api);

      expect(find.text('Needs you'), findsNothing);
      final birthdays = tester.getRect(find.ancestor(of: find.text('Birthdays this week'), matching: find.byType(DashboardCard)).first);
      expect(birthdays.left, greaterThan(tester.getRect(find.byType(DashboardWorkedChart)).right));
    });

    testWidgets('rows with nothing to do are left out', (tester) async {
      await _pump(tester, FakeDashboardApi()..answer = dashboardWith(toReview: 0, employeesSetUp: 124));

      expect(find.text('Corrections waiting'), findsOneWidget);
      expect(find.text('Days to review'), findsNothing);
      expect(find.text('1 thing'), findsOneWidget);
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

  group('birthdays (Figma V10.2 1782:2)', () {
    final birthdays = [
      DashboardBirthday(id: 1, firstName: 'Hanne', lastName: 'Claes', code: 'HCL', date: DateTime(2026, 10, 31)),
      DashboardBirthday(id: 7, firstName: 'Kevin', lastName: 'De Vos', code: 'KDV', date: DateTime(2026, 11, 3)),
      DashboardBirthday(id: 8, firstName: 'Sofie', lastName: 'Claeys', code: 'SCL', date: DateTime(2026, 11, 5)),
    ];

    testWidgets('this week\'s birthdays, two until HR asks for all, under Needs you', (tester) async {
      await _pump(tester, FakeDashboardApi()..answer = dashboardWith(birthdays: birthdays));

      expect(find.text('Birthdays this week'), findsOneWidget);
      expect(find.text('Hanne Claes \u{1F382}'), findsOneWidget);
      expect(find.text('Tue 3 Nov'), findsOneWidget);
      expect(find.text('Thu 5 Nov'), findsNothing);
      Rect card(String title) =>
          tester.getRect(find.ancestor(of: find.text(title), matching: find.byType(DashboardCard)).first);
      expect(card('Birthdays this week').top, greaterThan(card('Needs you').bottom));
      expect(card('Birthdays this week').bottom, lessThanOrEqualTo(tester.getRect(find.byType(DashboardWorkedChart)).bottom + 0.5));

      await tester.tap(find.text('See all 3'));
      await tester.pump();
      expect(find.text('Thu 5 Nov'), findsOneWidget);
      await tester.tap(find.text('Show fewer'));
      await tester.pump();
      expect(find.text('Thu 5 Nov'), findsNothing);
    });

    testWidgets('no card when nobody has a birthday this week', (tester) async {
      await _pump(tester, FakeDashboardApi());
      expect(find.text('Birthdays this week'), findsNothing);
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

      await tester.tap(_periodButton);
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

      await tester.tap(_periodButton);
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

      await tester.tap(_periodButton);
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

      await tester.tap(_periodButton);
      await tester.pumpAndSettle();

      final next = tester.widget<IconButton>(find.widgetWithIcon(IconButton, Icons.chevron_right));
      expect(next.onPressed, isNull);
    });

    testWidgets('going back a month shows it', (tester) async {
      final api = FakeDashboardApi();
      await _pump(tester, api);

      await tester.tap(_periodButton);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Previous month'));
      await tester.pump();

      expect(find.text('August 2026'), findsOneWidget);
      expect(find.text('September 2026'), findsOneWidget);
    });

    testWidgets('a date typed any way is read on Enter: tidied, shown in the calendar and counted', (tester) async {
      final api = FakeDashboardApi();
      await _pump(tester, api);
      await tester.tap(_periodButton);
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
      await tester.tap(_periodButton);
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
      await tester.tap(_periodButton);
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
      await tester.tap(_periodButton);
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
      await tester.tap(_periodButton);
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
      await tester.tap(_periodButton);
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

      await tester.tap(_periodButton);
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
              body: DashboardScreen(api: api ?? FakeDashboardApi(), store: MemorySessionStore(), today: () => _today),
            ),
          ),
          for (final path in ['/time-records', '/employees'])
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
      expect((await open(tester, 'Not started')).single.queryParameters, {'status': 'not_started', 'from': '2026-10-31', 'to': '2026-10-31'});
    });

    testWidgets('a line under the ring opens today in Time records', (tester) async {
      final uri = (await open(tester, '1 not in, their start has passed')).single;
      expect(uri.path, '/time-records');
      expect(uri.queryParameters, {'from': '2026-10-31', 'to': '2026-10-31'});
    });

    testWidgets('a person of today opens their day in Time records', (tester) async {
      final uri = (await open(tester, 'Nicolas Lambert')).single;
      expect(uri.path, '/time-records');
      expect(uri.queryParameters, {'from': '2026-10-31', 'to': '2026-10-31', 'search': 'NLA'});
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
      final uri = (await openAt(tester, chart, at: const Offset(54, 40))).single;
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
}
