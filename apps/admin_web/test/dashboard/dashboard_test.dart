import 'package:admin_web/src/period/chosen_period.dart';
import 'package:admin_web/src/period/period_text.dart';
import 'package:admin_web/src/dashboard/dashboard_screen.dart';
import 'package:admin_web/src/dashboard/dashboard_today.dart';
import 'package:admin_web/src/dashboard/dashboard_card.dart';
import 'package:admin_web/src/dashboard/fitting_rows.dart';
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

  testWidgets('opens on the last 7 days: right now, the hours, what needs HR and today (Figma 1646:2)', (tester) async {
    final api = FakeDashboardApi();

    await _pump(tester, api);

    expect(api.calls, [(DateTime(2026, 10, 25), DateTime(2026, 10, 31))]);
    expect(find.text('Good morning, Hanne'), findsOneWidget);
    expect(find.text('Saturday 31 October'), findsOneWidget);
    expect(find.text('Last 7 days'), findsOneWidget);
    expect(find.text('25 – 31 Oct 2026'), findsOneWidget);
    expect(find.text('RIGHT NOW'), findsOneWidget);
    expect(find.text('of 120 scheduled today'), findsOneWidget);
    expect(find.text('98'), findsNWidgets(2), reason: 'in the ring and in its legend');
    expect(find.text('WORKED, LAST 7 DAYS'), findsOneWidget);
    expect(find.textContaining('3,127h', findRichText: true), findsOneWidget);
    expect(find.textContaining('of 3,200h planned', findRichText: true), findsOneWidget);
    expect(find.text('Needs attention'), findsOneWidget);
    expect(find.text('See all 3'), findsOneWidget, reason: 'two rows until HR asks for all');
    expect(find.text('Employees not set up yet'), findsNothing);
    expect(find.text('Employees asked to change a time'), findsOneWidget);
    expect(find.text('Today'), findsOneWidget);
    for (final gone in ['Companies', 'Locations', 'Attendance', 'Employees by company', '91%', 'Dashboard']) {
      expect(find.text(gone), findsNothing, reason: gone);
    }
  });

  group('birthdays (Figma 1773:437)', () {
    final birthdays = [
      DashboardBirthday(id: 1, firstName: 'Hanne', lastName: 'Claes', code: 'HCL', date: DateTime(2026, 10, 31)),
      DashboardBirthday(id: 7, firstName: 'Kevin', lastName: 'De Vos', code: 'KDV', date: DateTime(2026, 11, 3)),
      DashboardBirthday(id: 8, firstName: 'Sofie', lastName: 'Claeys', code: 'SCL', date: DateTime(2026, 11, 5)),
    ];
    final people = [
      for (var i = 0; i < 12; i++)
        DashboardPerson(
          id: 100 + i,
          firstName: 'Person',
          lastName: '$i',
          code: 'P$i',
          status: DashboardPersonStatus.working,
          start: '08:00',
          birthdayToday: i == 0,
        ),
    ];

    testWidgets('this week\'s birthdays, two until HR asks for all; whose birthday it is has a cake in Today', (tester) async {
      final api = FakeDashboardApi()..answer = dashboardWith(birthdays: birthdays, people: people);
      await _pump(tester, api);

      expect(find.text('Birthdays this week'), findsOneWidget);
      expect(find.text('Today \u{1F382}'), findsOneWidget);
      expect(find.text('Tue 3 Nov'), findsOneWidget);
      expect(find.text('Thu 5 Nov'), findsNothing);
      expect(find.text('Person 0 \u{1F382}'), findsOneWidget, reason: 'first in Today, with a cake');
      expect(find.text('Person 1'), findsOneWidget);

      await tester.tap(find.text('See all 3').last);
      await tester.pump();
      expect(find.text('Thu 5 Nov'), findsOneWidget);
      await tester.tap(find.text('Show fewer'));
      await tester.pump();
      expect(find.text('Thu 5 Nov'), findsNothing);
    });

    testWidgets('no birthdays and two things to do: three people or more, and no gap under the last', (tester) async {
      final api = FakeDashboardApi()..answer = dashboardWith(people: people, employeesSetUp: 124);
      await _pump(tester, api);

      Rect card(String title) => tester.getRect(
        find.ancestor(of: find.text(title), matching: find.byType(DashboardCard)).first,
      );
      final fitting = tester.renderObject<RenderFittingRows>(find.byType(FittingRows));
      expect(fitting.shown, greaterThanOrEqualTo(3));
      expect(card('Today').bottom, moreOrLessEquals(card('Needs attention').bottom));
      final last = tester.getRect(find.text('P${fitting.shown - 1}').last);
      final listBottom = tester.getBottomLeft(find.byType(FittingRows)).dy;
      expect(listBottom - last.bottom, lessThan(40), reason: 'the leftover is shared between the rows');
    });

    testWidgets('no card when nobody has a birthday this week', (tester) async {
      await _pump(tester, FakeDashboardApi());
      expect(find.text('Birthdays this week'), findsNothing);
    });

    testWidgets('the bottoms line up: Today holds as many people as fit beside the left column', (tester) async {
      final api = FakeDashboardApi()..answer = dashboardWith(birthdays: birthdays, people: people);
      await _pump(tester, api);

      Rect card(String title) => tester.getRect(
        find.ancestor(of: find.text(title), matching: find.byType(DashboardCard)).first,
      );
      final fitting = tester.renderObject<RenderFittingRows>(find.byType(FittingRows));
      final shown = fitting.shown;
      expect(card('Today').bottom, moreOrLessEquals(card('Birthdays this week').bottom));
      expect(card('Today').top, moreOrLessEquals(card('Needs attention').top));
      expect(shown, inInclusiveRange(4, 11), reason: 'more than two, fewer than all twelve');
      expect(fitting.size.height, greaterThan(0));

      // HR opens every birthday: the left grows, so does Today, still level.
      await tester.tap(find.text('See all 3').last);
      await tester.pump();
      expect(card('Today').bottom, moreOrLessEquals(card('Birthdays this week').bottom));
      expect(fitting.shown, greaterThan(shown));
    });
  });

  testWidgets('the greeting follows the hour, and is plain without a name', (tester) async {
    await _pump(tester, FakeDashboardApi(), now: DateTime(2026, 10, 31, 14));
    expect(find.text('Good afternoon, Hanne'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await _pump(tester, FakeDashboardApi(), now: DateTime(2026, 10, 31, 19), firstName: null);
    expect(find.text('Good evening'), findsOneWidget);
  });

  testWidgets('today\'s people: who, and where their day stands', (tester) async {
    await _pump(tester, FakeDashboardApi());

    expect(find.text('Nicolas Lambert'), findsOneWidget);
    expect(find.text('Starts 07:30'), findsOneWidget);
    expect(find.text('TDU'), findsNWidgets(2), reason: 'no name: the code, twice');
    expect(find.text('Not started'), findsOneWidget, reason: 'no start in their schedule');
    expect(find.text('Since 08:27'), findsOneWidget);
    expect(find.text('07:28 – 15:58'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Nicolas Lambert')).dy,
      lessThan(tester.getTopLeft(find.text('Hanne Claes')).dy),
      reason: 'in the server\'s order',
    );
  });

  testWidgets('a longer period: the list is named after it, with worked of planned hours', (tester) async {
    final api = FakeDashboardApi()..answer = dashboardWith(periodPeople: dashboardPeriodPeople);

    await _pump(tester, api);

    final card = find.byType(DashboardToday);
    expect(find.descendant(of: card, matching: find.text('Last 7 days')), findsOneWidget);
    expect(find.descendant(of: card, matching: find.text('Today')), findsNothing);
    expect(find.text('21h of 40h'), findsOneWidget);
    expect(find.text('41h of 40h'), findsOneWidget);
    expect(find.text('Starts 07:30'), findsNothing, reason: 'today\'s list gave way');
    expect(find.text('TDU'), findsNWidgets(2), reason: 'no name: the code, twice');

    await tester.pumpWidget(const SizedBox());
    await _pump(tester, FakeDashboardApi()..answer = dashboardWith(periodPeople: const []));
    expect(find.text('Nobody was scheduled in this period.'), findsOneWidget);
  });

  testWidgets('nobody scheduled today says so', (tester) async {
    final api = FakeDashboardApi()..answer = dashboardWith(working: 0, finished: 0, notStarted: 0, people: const []);

    await _pump(tester, api);

    expect(find.text('Nobody is scheduled today.'), findsOneWidget);
    expect(find.text('of 0 scheduled today'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a custom period names its days over the bars', (tester) async {
    final store = MemorySessionStore()
      ..write('jitan.dashboard.period', ChosenPeriod(PeriodPreset.custom, DateTime(2026, 9, 1), DateTime(2026, 9, 5)).encode());

    await _pump(tester, FakeDashboardApi(), store: store);

    expect(find.text('WORKED, 1 – 5 SEP 2026'), findsOneWidget);
  });

  testWidgets('a clear day says so, one calm card', (tester) async {
    final api = FakeDashboardApi()..answer = dashboardWith(toReview: 0, corrections: 0, employeesSetUp: 124);

    await _pump(tester, api);

    expect(find.text('Nothing needs you'), findsOneWidget);
    expect(find.text('Every correction and day is up to date.'), findsOneWidget);
    expect(find.text('Needs attention'), findsNothing);
  });

  testWidgets('rows with nothing to do are left out', (tester) async {
    final api = FakeDashboardApi()..answer = dashboardWith(toReview: 0, employeesSetUp: 124);

    await _pump(tester, api);

    expect(find.text('Corrections waiting for you'), findsOneWidget);
    expect(find.text('Days to review'), findsNothing);
    expect(find.text('1 thing'), findsOneWidget);
  });

  testWidgets('Jitan’s setup not finished: one more row (Figma 1577:2), and only then', (tester) async {
    final clear = dashboardWith(toReview: 0, corrections: 0, employeesSetUp: 124);
    final api = FakeDashboardApi()..answer = Dashboard.fromJson(clear.toJson()..['setupFinished'] = false);

    await _pump(tester, api);

    expect(find.text('Needs attention'), findsOneWidget);
    expect(find.text('Jitan’s setup isn’t finished'), findsOneWidget);
    expect(find.text('Ask IT'), findsOneWidget);
    expect(find.text('Nothing needs you'), findsNothing);
    expect(clear.setupFinished, isTrue, reason: 'finished unless the server says otherwise');
  });

  testWidgets('a period with no bars draws nothing and does not fail', (tester) async {
    final api = FakeDashboardApi()..answer = dashboardWith(bars: 0);

    await _pump(tester, api);

    expect(find.byType(Tooltip), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a few bars carry their hours; many do not', (tester) async {
    await _pump(tester, FakeDashboardApi());
    expect(find.text('600'), findsOneWidget, reason: 'the first bar: 36,000 minutes');

    await tester.pumpWidget(const SizedBox());
    await _pump(tester, FakeDashboardApi()..answer = dashboardWith(bars: 31));
    expect(find.text('600'), findsNothing);
    expect(find.byType(Tooltip), findsNWidgets(31));
  });

  testWidgets('one day is a single line: the share of the planned hours and what is left', (tester) async {
    const day = Dashboard(
      working: 1,
      finished: 0,
      notStarted: 0,
      people: [],
      employees: 1,
      employeesSetUp: 1,
      registeredMinutes: 24720,
      plannedMinutes: 45120,
      bucketSize: DashboardBucketSize.day,
      buckets: [],
      toReview: 0,
      correctionsWaiting: 0,
    );
    Dashboard of(DateTime date, int worked) => Dashboard.fromJson({
      ...day.toJson(),
      'buckets': [
        DashboardHoursBucket(from: date, to: date, registeredMinutes: worked, plannedMinutes: 45120).toJson(),
      ],
    });

    await _pump(tester, FakeDashboardApi()..answer = of(DateTime.utc(2026, 10, 31), 24720));
    expect(find.text('55% of today’s planned hours'), findsOneWidget);
    expect(find.text('340h to go'), findsOneWidget);
    expect(find.byType(Tooltip), findsNothing, reason: 'no bars');

    await tester.pumpWidget(const SizedBox());
    await _pump(tester, FakeDashboardApi()..answer = of(DateTime.utc(2026, 10, 30), 45240));
    expect(find.text('100% of the planned hours'), findsOneWidget, reason: 'another day than today');
    expect(find.text('2h over'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('weeks are named by their days, and a bar under the pointer shows its card', (tester) async {
    final weeks = Dashboard.fromJson({
      ...dashboardWith(bars: 0).toJson(),
      'bucketSize': 'week',
      'buckets': [
        DashboardHoursBucket(from: DateTime.utc(2026, 9, 28), to: DateTime.utc(2026, 10, 4), registeredMinutes: 185220, plannedMinutes: 192000).toJson(),
        DashboardHoursBucket(from: DateTime.utc(2026, 10, 5), to: DateTime.utc(2026, 10, 11), registeredMinutes: 192600, plannedMinutes: 192000).toJson(),
      ],
    });

    await _pump(tester, FakeDashboardApi()..answer = weeks);

    expect(find.text('28 Sep – 4 Oct'), findsOneWidget);
    expect(find.text('5 – 11 Oct'), findsOneWidget);
    expect(find.text('3,087'), findsOneWidget, reason: 'wide bars carry their hours');

    final cards = tester.widgetList<Tooltip>(find.byType(Tooltip)).map((t) => t.richMessage!.toPlainText()).toList();
    expect(cards.first, '28 Sep – 4 Oct 2026\n3087h worked\nof 3200h planned · 113h short');
    expect(cards.last, '5 – 11 Oct 2026\n3210h worked\nof 3200h planned · 10h over');
  });

  testWidgets('a failure offers a retry that loads again', (tester) async {
    final api = FakeDashboardApi()..fail = const ApiClientException.network('offline');

    await _pump(tester, api);

    api.fail = null;
    await tester.tap(find.text('The dashboard could not be loaded. Try again →'));
    await tester.pump();
    await tester.pump();

    expect(find.text('Needs attention'), findsOneWidget);
  });

  group('picker', () {
    testWidgets('nothing changes until Apply', (tester) async {
      final api = FakeDashboardApi();
      await _pump(tester, api);

      await tester.tap(find.text('Last 7 days'));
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

      await tester.tap(find.text('Last 7 days'));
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

      await tester.tap(find.text('Last 7 days'));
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

      await tester.tap(find.text('Last 7 days'));
      await tester.pumpAndSettle();

      final next = tester.widget<IconButton>(find.widgetWithIcon(IconButton, Icons.chevron_right));
      expect(next.onPressed, isNull);
    });

    testWidgets('going back a month shows it', (tester) async {
      final api = FakeDashboardApi();
      await _pump(tester, api);

      await tester.tap(find.text('Last 7 days'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Previous month'));
      await tester.pump();

      expect(find.text('August 2026'), findsOneWidget);
      expect(find.text('September 2026'), findsOneWidget);
    });

    testWidgets('a date typed any way is read on Enter: tidied, shown in the calendar and counted', (tester) async {
      final api = FakeDashboardApi();
      await _pump(tester, api);
      await tester.tap(find.text('Last 7 days'));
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
      await tester.tap(find.text('Last 7 days'));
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
      await tester.tap(find.text('Last 7 days'));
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
      await tester.tap(find.text('Last 7 days'));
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
      await tester.tap(find.text('Last 7 days'));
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
      await tester.tap(find.text('Last 7 days'));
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

      await tester.tap(find.text('Last 7 days'));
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

  testWidgets('Worked hours, with the travel next to it (D46)', (tester) async {
    final api = FakeDashboardApi()..answer = dashboardWith(travel: 4505);

    await _pump(tester, api);

    expect(find.textContaining('of 3,200h planned · 75h travel', findRichText: true), findsOneWidget);
  });

  group('each attention row opens what it counted', () {
    Future<List<Uri>> openAt(
      WidgetTester tester,
      Finder target, {
      FakeDashboardApi? api,
      SessionStore? store,
      bool unfold = false,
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
        await tester.tap(find.text('See all 3'));
        await tester.pumpAndSettle();
      }
      await tester.tap(target.first);
      await tester.pumpAndSettle();
      return opened;
    }

    Future<List<Uri>> open(WidgetTester tester, String row, {bool unfold = false}) =>
        openAt(tester, find.text(row), unfold: unfold);

    testWidgets('corrections: Time records waiting for HR, the last 62 days the server counts', (tester) async {
      final uri = (await open(tester, 'Corrections waiting for you')).single;
      expect(uri.path, '/time-records');
      expect(uri.queryParameters, {'status': 'pending_review', 'from': '2026-08-31', 'to': '2026-10-31'});
    });

    testWidgets('days to review: Time records to review, in the Dashboard’s period', (tester) async {
      final uri = (await open(tester, 'Days to review')).single;
      expect(uri.queryParameters, {'status': 'to_review', 'from': '2026-10-25', 'to': '2026-10-31'});
    });

    testWidgets('the ring: working opens today’s Time records with that status', (tester) async {
      // The word is also the ring's caption; the legend row is the one to click.
      expect((await openAt(tester, find.text('working').last)).single.queryParameters, {'status': 'working', 'from': '2026-10-31', 'to': '2026-10-31'});
    });

    testWidgets('the ring: finished', (tester) async {
      expect((await open(tester, 'finished')).single.queryParameters['status'], 'finished');
    });

    testWidgets('a person of today opens their day in the Time records list', (tester) async {
      final uri = (await open(tester, 'Nicolas Lambert')).single;
      expect(uri.path, '/time-records');
      expect(uri.queryParameters, {'from': '2026-10-31', 'to': '2026-10-31', 'search': 'NLA'});
    });

    testWidgets('a person of a longer period opens their days of that period in Time records', (tester) async {
      final api = FakeDashboardApi()..answer = dashboardWith(periodPeople: dashboardPeriodPeople);

      final uri = (await openAt(tester, find.text('Nicolas Lambert'), api: api)).single;

      expect(uri.path, '/time-records');
      expect(uri.queryParameters, {'from': '2026-10-25', 'to': '2026-10-31', 'search': 'NLA'});
    });

    testWidgets('See everyone of a longer period opens Reports', (tester) async {
      final api = FakeDashboardApi()..answer = dashboardWith(periodPeople: dashboardPeriodPeople);
      final uri = (await openAt(tester, find.text('See everyone'), api: api)).single;
      expect(uri.path, '/reports');
      expect(uri.queryParameters, isEmpty);
    });

    testWidgets('See everyone opens today in Time records', (tester) async {
      final uri = (await open(tester, 'See everyone')).single;
      expect(uri.path, '/time-records');
      expect(uri.queryParameters, {'from': '2026-10-31', 'to': '2026-10-31'});
    });

    testWidgets('a bar opens its days in Time records', (tester) async {
      final uri = (await openAt(tester, find.byType(Tooltip))).single;
      expect(uri.path, '/time-records');
      expect(uri.queryParameters, {'from': '2026-10-01', 'to': '2026-10-01'});
    });

    testWidgets('the ring: not started opens today’s Time records, not started', (tester) async {
      expect((await open(tester, 'not started')).single.queryParameters, {'status': 'not_started', 'from': '2026-10-31', 'to': '2026-10-31'});
    });

    testWidgets('not set up: Employees filtered on it', (tester) async {
      final uri = (await open(tester, 'Employees not set up yet', unfold: true)).single;
      expect(uri.toString(), '/employees?status=not_set_up');
    });
  });
}
