import 'package:employee_mobile/src/app/employee_app.dart';
import 'package:employee_mobile/src/device/device_settings.dart';
import 'package:employee_mobile/src/home/home_clock.dart';
import 'package:employee_mobile/src/today/entry_clock.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../support/fake_jitan_server.dart';

/// Today (Figma 1444:3, 1436:128, 1436:2/43/84, 1436:172, 1436:213; greeting
/// 1452:2), against the fake server's rules (D30, D31, D13).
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

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.ensureVisible(find.text(text));
    await tester.tap(find.text(text));
    await settle(tester);
  }

  Future<void> enterTime(WidgetTester tester, String hours, String minutes) async {
    await tester.enterText(find.byType(TextField).at(0), hours);
    await tester.enterText(find.byType(TextField).at(1), minutes);
    await tester.pump();
  }

  for (final (hour, greeting) in [(9, 'Good morning,\nDisan.'), (14, 'Good afternoon,\nDisan.'), (19, 'Good evening,\nDisan.')]) {
    testWidgets('at $hour:00 the greeting is "$greeting"', (tester) async {
      now = DateTime(2026, 10, 22, hour);
      await startApp(tester);
      expect(find.text(greeting), findsOneWidget);
    });
  }

  testWidgets('on their birthday: "Happy birthday," and the name on the next line (Figma 1773:603)', (tester) async {
    h.server.birthday = {'day': 22, 'month': 10};
    await startApp(tester);
    expect(find.text('Happy birthday,\nDisan! \u{1F382}'), findsOneWidget);
    expect(find.text('Good morning,\nDisan.'), findsNothing);
  });

  testWidgets('the day after, the usual greeting', (tester) async {
    h.server.birthday = {'day': 21, 'month': 10};
    await startApp(tester);
    expect(find.text('Good morning,\nDisan.'), findsOneWidget);
  });

  testWidgets('Start work reloads the current project, so the default shows at once', (tester) async {
    await startApp(tester);
    final before = h.server.requestsTo('/me/activity').length;

    await tap(tester, 'Start work');

    expect(h.server.requestsTo('/me/activity').length, greaterThan(before));
  });

  testWidgets('not started: the schedule; Start work → working; Finish work → complete with the registered time', (tester) async {
    await startApp(tester);
    expect(find.text('Tap Start work when you begin.'), findsOneWidget);
    expect(find.byType(HomeClock), findsOneWidget);
    expect(find.text('Planned 08:00 – 16:30 · 30 min break'), findsOneWidget, reason: 'the line under the clock');
    expect(find.text('Home'), findsOneWidget);

    await tap(tester, 'Start work');
    expect(h.server.registrations.single, {
      'boundary': 'start',
      'method': 'manual',
      'entry': 'now',
      'at': DateTime(2026, 10, 22, 9).toUtc().toIso8601String(),
      'reason': null,
    });
    expect(find.textContaining('You’re working'), findsOneWidget);
    expect(find.text('Since 09:00 · planned finish 16:30'), findsOneWidget);
    expect(find.byType(HomeClock), findsOneWidget, reason: 'the same clock in every state');
    expect(find.text('0h 00m of 8h 00m'), findsOneWidget, reason: 'the total is the line under the clock');

    now = DateTime(2026, 10, 22, 11, 14);
    await tester.pump(const Duration(seconds: 31));
    expect(find.text('2h 14m of 8h 00m'), findsOneWidget, reason: 'registered today moves on');

    now = DateTime(2026, 10, 22, 17, 7);
    await tap(tester, 'Finish work');
    expect(h.server.registrations.last['boundary'], 'finish');
    expect(find.textContaining('Your day is done'), findsOneWidget);
    expect(find.text('7h 37m of 8h 00m · 30 min break'), findsOneWidget, reason: '09:00–17:07 minus the 30 min break, from the server');
    expect(find.text('7h 37m'), findsOneWidget, reason: 'the week so far');
    expect(find.text('09:00 – 17:07'), findsOneWidget);
    expect(find.text('Finish work'), findsNothing);
  });

  testWidgets('Finish well before the planned finish asks first; "Keep working" sends nothing (Figma 1903:79)', (tester) async {
    await startApp(tester);
    await tap(tester, 'Start work');

    now = DateTime(2026, 10, 22, 12, 48);
    await tester.pump(const Duration(seconds: 31));
    await tap(tester, 'Finish work');
    expect(find.text('Finish work at 12:48?'), findsOneWidget);
    expect(find.text('Your planned finish is 16:30.\nYou’ve worked 3h 48m so far.'), findsOneWidget);
    expect(h.server.registrations.where((r) => r['boundary'] == 'finish'), isEmpty, reason: 'nothing is sent before the answer');

    await tap(tester, 'Keep working');
    expect(find.text('Finish work at 12:48?'), findsNothing);
    expect(h.server.registrations.where((r) => r['boundary'] == 'finish'), isEmpty);
    expect(find.textContaining('You’re working'), findsOneWidget);

    await tap(tester, 'Finish work');
    await tester.tap(find.descendant(of: find.byType(BottomSheet), matching: find.text('Finish work')));
    await settle(tester);
    expect(h.server.registrations.last['boundary'], 'finish');
    expect(find.textContaining('Your day is done'), findsOneWidget);
  });

  testWidgets('Finish from half an hour before the planned finish is one tap, as on a normal day', (tester) async {
    await startApp(tester);
    await tap(tester, 'Start work');

    now = DateTime(2026, 10, 22, 16);
    await tap(tester, 'Finish work');
    expect(find.byType(BottomSheet), findsNothing);
    expect(h.server.registrations.last['boundary'], 'finish');
  });

  testWidgets('registered today deducts the break once the day is over 4 hours, as the finished day does (D13a)', (tester) async {
    await startApp(tester);
    await tap(tester, 'Start work');

    now = DateTime(2026, 10, 22, 12, 15);
    await tester.pump(const Duration(seconds: 31));
    expect(find.text('3h 15m of 8h 00m'), findsOneWidget, reason: '09:00–12:15 is not over 4 hours: no break yet');

    now = DateTime(2026, 10, 22, 13, 30);
    await tester.pump(const Duration(seconds: 31));
    expect(find.text('4h 00m of 8h 00m'), findsOneWidget, reason: '4h 30m: the whole 30 min break comes off');
  });

  testWidgets('a short finished day keeps its break: no "30 min break" beside the total (D13a)', (tester) async {
    await startApp(tester);
    await tap(tester, 'Start work');

    now = DateTime(2026, 10, 22, 12, 45);
    await tap(tester, 'Finish work');
    await tester.tap(find.descendant(of: find.byType(BottomSheet), matching: find.text('Finish work')));
    await settle(tester);
    expect(find.text('3h 45m of 8h 00m'), findsOneWidget, reason: '09:00–12:45 is not over 4 hours');
    expect(find.textContaining('min break'), findsNothing);
  });

  testWidgets('the day done: the last project leads back; choosing it starts the day again (Figma 1904:4)', (tester) async {
    const project = MyProject(id: 5, name: 'P-1071 Roof repairs', isClient: true, placeName: 'Tournai');
    h.server.activity = MyActivity(
      enabled: true,
      current: CurrentActivity(kind: ActivityKind.clientOnSite, since: DateTime(2026, 10, 22, 9).toUtc(), project: project),
      projects: [MyProject(id: 5, name: 'P-1071 Roof repairs', isClient: true, placeName: 'Tournai', lastUsed: DateTime.utc(2026, 10, 22))],
      companies: const [MyCompany(id: 7, name: 'Almeco', isDefault: true)],
    );
    await startApp(tester);
    await tap(tester, 'Start work');
    now = DateTime(2026, 10, 22, 17, 7);
    await tap(tester, 'Finish work');

    expect(find.textContaining('Your day is done'), findsOneWidget);
    expect(find.text('Last project · until 17:07'), findsOneWidget);
    await tap(tester, 'P-1071 Roof repairs');
    expect(find.text('What are you working on?'), findsOneWidget);
    expect(find.text('Now'), findsNothing);

    now = DateTime(2026, 10, 22, 17, 20);
    await tap(tester, 'P-1071 Roof repairs');
    expect(h.server.registrations.last, containsPair('boundary', 'start'), reason: 'the day starts again first');
  });

  testWidgets('back in the foreground, the day is loaded again (e.g. after HR approved)', (tester) async {
    await startApp(tester);
    final before = h.server.requestsTo('/me/today').length;

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await settle(tester);

    expect(h.server.requestsTo('/me/today').length, before + 1);
  });

  testWidgets('forgot to start: a reason is required, Use scheduled time, then it waits for HR', (tester) async {
    now = DateTime(2026, 10, 22, 10);
    await startApp(tester);

    await tap(tester, 'Forgot to start? Enter when you arrived');
    expect(find.text('When did you arrive?'), findsOneWidget);
    expect(find.text('You forgot to start. Enter when you arrived.'), findsOneWidget);
    final confirm = find.widgetWithText(FilledButton, 'Confirm start time');
    expect(tester.widget<FilledButton>(confirm).onPressed, isNull, reason: 'no reason yet');

    await tap(tester, 'Use it');
    expect([for (final f in tester.widgetList<TextField>(find.byType(TextField)).take(2)) f.controller!.text], ['08', '00']);
    await tester.enterText(find.byType(TextField).at(2), 'Forgot to register when I came in.');
    await tester.pump();
    await tap(tester, 'Confirm start time');

    expect(h.server.registrations.single, containsPair('entry', 'corrected'));
    expect(h.server.registrations.single['reason'], 'Forgot to register when I came in.');
    expect(h.server.registrations.single['at'], DateTime(2026, 10, 22, 8).toUtc().toIso8601String());
    expect(find.textContaining('You’re working'), findsOneWidget);
    expect(find.text('Since 08:00 · Your start time waits for HR'), findsOneWidget);
  });

  testWidgets('the clock shows the time now and the planned day with its break (Figma 1836:2)', (tester) async {
    await startApp(tester);
    final clock = tester.widget<HomeClock>(find.byType(HomeClock));
    expect(clock.now, now);
    expect((clock.plannedStart, clock.plannedFinish), ('08:00', '16:30'));
    expect(tester.getSize(find.byType(HomeClock)), const Size(280, 280), reason: 'one size in every state');

    await tap(tester, 'Start work');
    expect(tester.getSize(find.byType(HomeClock)), const Size(280, 280));
    expect(find.textContaining('of 8h 00m'), findsOneWidget, reason: '08:00–16:30 minus the 30 min break');
  });

  testWidgets('This week sits at the bottom of Home and opens Period on the week; the tab opens it on the day', (tester) async {
    h.server.pastDays['2026-10-20'] = (
      {'employeeId': 1, 'employeeCode': '', 'date': '2026-10-20', 'status': 'complete', 'events': <Object?>[]},
      450,
    );
    await startApp(tester);
    expect(find.text('This week'), findsOneWidget);
    expect(find.text('7h 30m'), findsOneWidget, reason: 'the same number as Period’s week');
    expect(find.text('of 40h'), findsOneWidget);

    await tap(tester, 'This week');
    expect(find.text('19–25 October 2026'), findsOneWidget, reason: 'Period on the week');

    await tap(tester, 'Home');
    await tap(tester, 'Period');
    expect(find.text('Thursday 22 October'), findsOneWidget, reason: 'the tab opens Period on the day');
  });

  testWidgets('a refresh that fails keeps the day and says so; Try again loads it again (Figma 1602:2)', (tester) async {
    await startApp(tester);
    await tap(tester, 'Start work');
    expect(find.textContaining('You’re working'), findsOneWidget);

    h.server.dropNext.add('/me/today');
    await tester.fling(find.byType(SingleChildScrollView).first, const Offset(0, 400), 1000);
    await settle(tester);
    expect(find.textContaining('You’re working'), findsOneWidget, reason: 'the day already loaded stays');
    expect(find.text('Couldn’t refresh ·'), findsOneWidget);

    await tap(tester, 'Try again');
    expect(find.text('Couldn’t refresh ·'), findsNothing);
    expect(find.textContaining('You’re working'), findsOneWidget);
  });

  testWidgets('a start waiting for HR counts from its rounded time, as a normal start does', (tester) async {
    // Entered 06:04; rounded up to the next quarter it counts from 06:15 once
    // approved (the server's preview).
    h.server.registrations.add({
      'boundary': 'start',
      'entry': 'corrected',
      'at': DateTime(2026, 10, 22, 6, 4).toUtc().toIso8601String(),
      'reason': 'Forgot',
    });
    h.server.pendingRounded = DateTime(2026, 10, 22, 6, 15);
    h.server.firstDay = false;
    now = DateTime(2026, 10, 22, 9, 30);
    await startApp(tester);

    expect(find.text('Since 06:04 · Your start time waits for HR'), findsOneWidget, reason: 'shown as entered');
    expect(find.textContaining('3h 15m'), findsOneWidget, reason: 'counted from 06:15, as it will count, not 3h 26m from 06:04');
  });

  testWidgets('finished earlier: the finish correction waits for HR; the day shows WAITING FOR HR and no total', (tester) async {
    await startApp(tester);
    await tap(tester, 'Start work');
    now = DateTime(2026, 10, 22, 18);
    await tester.pump(const Duration(seconds: 31));

    await tap(tester, 'Finished earlier? Enter the time');
    expect(find.text('When did you finish?'), findsOneWidget);
    await enterTime(tester, '16', '41');
    final clock = tester.widget<EntryClock>(find.byType(EntryClock));
    expect(clock.time, (16, 41), reason: 'the clock on top shows the time being entered (Figma 1858:2)');
    expect(clock.planned, isNotEmpty, reason: 'on the planned day');
    await tester.enterText(find.byType(TextField).at(2), 'Left without registering.');
    await tester.pump();
    await tap(tester, 'Confirm finish time');

    expect(h.server.registrations.last, containsPair('boundary', 'finish'));
    expect(find.textContaining('Your day is done'), findsOneWidget);
    expect(
      find.text('Waiting for HR\nYour total shows once HR approves the correction.'),
      findsOneWidget,
      reason: 'instead of the total under the clock',
    );
    expect(find.text('09:00 – 16:41'), findsOneWidget);
    // The sent time is amber until HR approves it; the start is not.
    final times = (tester.widget<RichText>(find.text('09:00 – 16:41', findRichText: true)).text as TextSpan).children!.single as TextSpan;
    final [start, _, finish] = times.children!.cast<TextSpan>();
    expect((start.text, start.style?.color), ('09:00', null));
    expect((finish.text, finish.style?.color), ('16:41', JitanColors.warning));
  });

  testWidgets('a time still to come is refused before sending', (tester) async {
    await startApp(tester);
    await tap(tester, 'Forgot to start? Enter when you arrived');
    await enterTime(tester, '10', '30');
    await tester.enterText(find.byType(TextField).at(2), 'x');
    await tester.pump();
    await tap(tester, 'Confirm start time');

    expect(find.text('This time is still to come.'), findsOneWidget);
    expect(h.server.registrations, isEmpty);
    JitanMobileButton confirm() => tester.widget<JitanMobileButton>(find.widgetWithText(JitanMobileButton, 'Confirm start time'));
    expect(confirm().onPressed, isNull, reason: 'the button waits for another time (Figma 1588:357)');

    await enterTime(tester, '08', '30');
    expect(find.text('This time is still to come.'), findsNothing);
    expect(confirm().onPressed, isNotNull);
  });

  testWidgets('a finish before the start is said at once and not sent; after the start it goes (2026-12-21)', (tester) async {
    await startApp(tester);
    await tap(tester, 'Start work');
    now = DateTime(2026, 10, 22, 11);
    await tester.pump(const Duration(seconds: 31));
    final sent = h.server.registrations.length;

    await tap(tester, 'Finished earlier? Enter the time');
    await enterTime(tester, '08', '30');
    await tester.enterText(find.byType(TextField).at(2), 'Left without registering.');
    await tester.pump();
    await tap(tester, 'Confirm finish time');

    expect(find.text('This is before your start at 09:00.'), findsOneWidget);
    expect(h.server.registrations, hasLength(sent));
    JitanMobileButton confirm() => tester.widget<JitanMobileButton>(find.widgetWithText(JitanMobileButton, 'Confirm finish time'));
    expect(confirm().onPressed, isNull);

    await enterTime(tester, '10', '15');
    expect(find.text('This is before your start at 09:00.'), findsNothing);
    await tap(tester, 'Confirm finish time');
    expect(h.server.registrations, hasLength(sent + 1));
  });

  testWidgets('a correction the server refuses: the red note, and confirming again', (tester) async {
    await startApp(tester);
    await tap(tester, 'Forgot to start? Enter when you arrived');
    await tester.enterText(find.byType(TextField).at(2), 'Forgot');
    await tester.pump();
    h.server.refuseNextRegistration = 'validation_failed';
    await tap(tester, 'Confirm start time');

    expect(find.text('Your start time wasn’t saved'), findsOneWidget);
    expect(find.text('This time isn’t possible. Check it and try again.'), findsOneWidget);
    await tap(tester, 'Confirm start time');
    expect(find.textContaining('You’re working'), findsOneWidget);
  });

  testWidgets('Start work without a connection: not saved, nothing shown as started', (tester) async {
    await startApp(tester);
    h.server.dropNext.add('/me/time-registrations');
    await tap(tester, 'Start work');

    expect(find.text('Your start time wasn’t saved'), findsOneWidget);
    expect(find.text('Check your connection and try again.'), findsOneWidget);
    expect(find.textContaining('You’re working'), findsNothing);
  });

  testWidgets('the day can not be loaded: Try again', (tester) async {
    h.server.dropNext.add('/me/today');
    await startApp(tester);
    expect(find.text('Your day couldn’t be loaded'), findsOneWidget);

    await tap(tester, 'Try again');
    expect(find.text('Good morning,\nDisan.'), findsOneWidget);
  });

  testWidgets('Android back key: from a tab to Home first; from a page opened on a tab, back to that tab', (tester) async {
    await startApp(tester);

    for (final tab in ['Period', 'QR', 'Profile']) {
      await tap(tester, tab);
      await tester.binding.handlePopRoute();
      await settle(tester);
      expect(find.widgetWithText(JitanMobileButton, 'Start work'), findsOneWidget, reason: 'back from $tab shows Home');
    }

    await tap(tester, 'Profile');
    await tap(tester, 'Language');
    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(find.text('Registration method'), findsOneWidget, reason: 'back from Language shows Profile');
  });

  testWidgets('the back button is "←" on Android and "‹" on iPhone', (tester) async {
    await startApp(tester);
    await tap(tester, 'Profile');
    await tap(tester, 'Language');
    expect(find.byIcon(Icons.arrow_back), findsOneWidget);
    expect(find.byIcon(Icons.chevron_left), findsNothing);

    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    await tester.pumpWidget(const SizedBox.shrink());
    await startApp(tester);
    await tap(tester, 'Profile');
    await tap(tester, 'Language');
    expect(find.byIcon(Icons.chevron_left), findsOneWidget);
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('no schedule today; Profile opens from the bar', (tester) async {
    h.server
      ..scheduledStart = null
      ..scheduledFinish = null
      ..breakMinutes = null;
    await startApp(tester);
    expect(find.text('No schedule today'), findsOneWidget);

    await tap(tester, 'Profile');
    expect(find.text('Registration method'), findsOneWidget);
  });

  testWidgets('working: the project with Switch, and only the worked total under the clock (Figma 1908:79)', (tester) async {
    final since = DateTime(2026, 10, 22, 9).toUtc();
    const project = MyProject(id: 4, name: 'P-1042 Office refurbishment', isClient: true, placeName: 'Antwerp');
    h.server.activity = MyActivity(
      enabled: true,
      current: CurrentActivity(kind: ActivityKind.clientOnSite, since: since, project: project),
      projects: const [project],
      companies: const [MyCompany(id: 7, name: 'Almeco', isDefault: true)],
      breakdown: const ActivityBreakdown(clientMinutes: 120, transportMinutes: 42, trips: 1, distanceMetres: 36000),
      today: const [
        ActivityEntry(timeLocal: '09:00', kind: ActivityKind.clientOnSite, projectName: 'P-1042 Office refurbishment'),
        ActivityEntry(timeLocal: '10:12', kind: ActivityKind.transport, metres: 36000),
        ActivityEntry(timeLocal: '11:02', kind: ActivityKind.clientOnSite, placeName: 'Cooling towers'),
      ],
    );
    await startApp(tester);
    await tap(tester, 'Start work');

    expect(find.text('P-1042 Office refurbishment'), findsOneWidget);
    expect(find.byIcon(Icons.swap_horiz), findsOneWidget);
    expect(find.textContaining('of 8h 00m', findRichText: true), findsOneWidget);
    expect(
      find.textContaining('travel', findRichText: true),
      findsNothing,
      reason: 'travel is on its Transport line in Period, never in or beside the total (D46, 2026-12-21)',
    );
    expect(find.text('Cooling towers'), findsNothing, reason: 'the moments of the day are in Period, behind "See the whole day"');

    await tap(tester, 'P-1042 Office refurbishment');
    expect(find.text('What are you working on?'), findsOneWidget);
  });

  testWidgets('every Home state fits a small phone (320 × 568) without overflowing', (tester) async {
    tester.view.physicalSize = const Size(640, 1136);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(EmployeeApp(services: h.services));
    await settle(tester);
    expect(find.byType(HomeClock), findsOneWidget);

    await tap(tester, 'Start work');
    expect(find.textContaining('You’re working'), findsOneWidget);
    await tap(tester, 'Finished earlier? Enter the time');
    expect(find.text('When did you finish?'), findsOneWidget);
    await tester.pageBack();
    await settle(tester);

    now = DateTime(2026, 10, 22, 17);
    await tap(tester, 'Finish work');
    expect(find.textContaining('Your day is done'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  group('what Home offers follows the registration method (product owner, 2026-11-12)', () {
    testWidgets('Automatic: no button, Jitan starts the day; "Start work now" still can', (tester) async {
      await h.services.settings.setRegistrationMethod(RegistrationMethod.automatic);
      await startApp(tester);

      expect(find.text('Jitan starts your day when you arrive.'), findsOneWidget);
      expect(find.byType(JitanMobileButton), findsNothing);
      await tap(tester, 'Start work now');
      expect(h.server.registrations.single, containsPair('entry', 'now'));

      expect(find.textContaining('You’re working'), findsOneWidget);
      expect(find.byType(JitanMobileButton), findsNothing);
      expect(find.text('Finish work now'), findsOneWidget);
    });

    testWidgets('Automatic without location access cannot register: the buttons are back', (tester) async {
      await h.services.settings.setRegistrationMethod(RegistrationMethod.automatic);
      h.permissions.backgroundLocationGranted = false;
      await startApp(tester);

      expect(find.text('Tap Start work when you begin.'), findsOneWidget);
      expect(find.widgetWithText(JitanMobileButton, 'Start work'), findsOneWidget);
    });

    testWidgets('QR: "Show my QR" opens the QR tab; the app is the quiet way', (tester) async {
      await h.services.settings.setRegistrationMethod(RegistrationMethod.qr);
      await startApp(tester);

      expect(find.text('Scan your QR when you arrive.'), findsOneWidget);
      expect(find.text('Start in the app instead'), findsOneWidget);
      await tap(tester, 'Show my QR');
      expect(find.text('My QR'), findsOneWidget);
    });

    testWidgets('QR, started in the app: still "Show my QR" to finish, or finish in the app', (tester) async {
      await h.services.settings.setRegistrationMethod(RegistrationMethod.qr);
      await startApp(tester);
      await tap(tester, 'Start in the app instead');

      expect(find.widgetWithText(JitanMobileButton, 'Show my QR'), findsOneWidget);
      now = DateTime(2026, 10, 22, 16, 30);
      await tap(tester, 'Finish in the app instead');
      expect(h.server.registrations.last, containsPair('boundary', 'finish'));
      expect(find.textContaining('Your day is done'), findsOneWidget);
    });

    testWidgets('a method changed in Profile shows on Home when coming back', (tester) async {
      await startApp(tester);
      expect(find.widgetWithText(JitanMobileButton, 'Start work'), findsOneWidget);

      await h.services.settings.setRegistrationMethod(RegistrationMethod.qr);
      await tap(tester, 'Profile');
      expect(find.text('QR'), findsNWidgets(2), reason: 'the row says "QR" in short, beside the tab');
      await tap(tester, 'Home');
      expect(find.widgetWithText(JitanMobileButton, 'Show my QR'), findsOneWidget);
    });
  });
}
