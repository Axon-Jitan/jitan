import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jitan_api_client/jitan_api_client.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:terminal/src/flow/terminal_controller.dart';
import 'package:terminal/src/screens/choose_project_screen.dart';

import 'support/fakes.dart';

void main() {
  Future<Harness> open(WidgetTester tester, {String? token = '1.secret'}) async {
    tester.view.physicalSize = const Size(1024, 768);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final h = Harness(token: token);
    await tester.pumpWidget(h.app());
    await tester.pump();
    await tester.pump();
    return h;
  }

  Future<void> leave(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  }

  Future<void> scan(WidgetTester tester, Harness h, [String code = 'employee-qr']) async {
    h.read!(code);
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  }

  group('connecting', () {
    testWidgets('a new tablet asks to connect, and a good code makes it ready, then the camera', (tester) async {
      final h = await open(tester, token: null);
      expect(find.text('Connect this tablet'), findsOneWidget);
      expect(find.text('New tablet'), findsOneWidget);

      await scan(tester, h, 'pairing-code');

      expect(h.api.pairs.single.deviceName, 'Samsung Tab A9');
      expect(find.text('This tablet is ready'), findsOneWidget);
      expect(h.store.saved, '1.secret');
      expect(h.token, '1.secret');

      await tester.pump(TerminalController.readyFor);
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Hold your Jitan QR up to the camera'), findsOneWidget);
      await leave(tester);
    });

    testWidgets('an old code says so and the camera stays', (tester) async {
      final h = await open(tester, token: null);
      h.api.failPair = refused(410, ApiErrorCode.qrExpired);

      await scan(tester, h, 'old-code');

      expect(find.text('That code has expired'), findsOneWidget);
      expect(h.store.saved, isNull);
      await leave(tester);
    });

    testWidgets('a tablet HR removed goes back to connecting, and forgets its secret', (tester) async {
      final h = await open(tester);
      h.api.failScan = refused(401, ApiErrorCode.unauthenticated);

      await scan(tester, h);

      expect(find.text('Connect this tablet'), findsOneWidget);
      expect(h.store.saved, isNull);
      expect(h.token, isNull);
      await leave(tester);
    });
  });

  group('scanning', () {
    testWidgets('nothing to tap: the camera is the home screen', (tester) async {
      final h = await open(tester);

      expect(find.text('09:42'), findsOneWidget);
      expect(find.text('Monday 2 November'), findsOneWidget);
      expect(find.text('Almeco Reception'), findsOneWidget);
      expect(h.read, isNotNull);
      expect(find.text('Visiting?'), findsNothing);
      await leave(tester);
    });

    testWidgets('checked in greets by name, shows the project and comes back by itself', (tester) async {
      final h = await open(tester);

      await scan(tester, h);

      expect(find.text('Good morning, Disan'), findsOneWidget);
      expect(find.text('Checked in'), findsOneWidget);
      expect(find.text('09:42'), findsOneWidget);
      expect(find.text('You’re working on'), findsOneWidget, reason: 'says which project the hours go to');
      expect(find.text('Cooling towers'), findsOneWidget);
      expect(find.text('Client site · Engis'), findsOneWidget);
      expect(find.bySemanticsLabel('Back to the camera in a moment'), findsOneWidget, reason: 'the bar that runs out');

      await tester.pump(TerminalController.resultFor);
      expect(find.text('Good morning, Disan'), findsOneWidget, reason: 'checking in stays longer, to change the project');
      await tester.pump(TerminalController.checkedInFor - TerminalController.resultFor);
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.textContaining('Disan'), findsNothing, reason: 'a shared tablet doesn’t keep a name up');
      await leave(tester);
    });

    testWidgets('a touch on checking in stops the countdown, until it is left alone', (tester) async {
      final h = await open(tester);
      await scan(tester, h);

      await tester.tap(find.text('Good morning, Disan'));
      await tester.pump();
      expect(find.bySemanticsLabel('Back to the camera in a moment'), findsNothing, reason: 'the bar is gone');
      await tester.pump(TerminalController.checkedInFor * 2);
      expect(find.text('Good morning, Disan'), findsOneWidget, reason: 'time to tap Change');

      await tester.pump(TerminalController.choiceIdleFor);
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.textContaining('Disan'), findsNothing, reason: 'left alone, the camera is back');
      await leave(tester);
    });

    testWidgets('checked out, and the same scan again', (tester) async {
      final h = await open(tester);
      h.api.result = scanResult(TerminalScanOutcome.checkedOut);

      await scan(tester, h);
      expect(find.text('See you tomorrow, Disan'), findsOneWidget);
      expect(find.text('Checked out'), findsOneWidget);
      expect(find.text('09:42'), findsOneWidget);

      h.controller.backToCamera();
      await tester.pump(const Duration(milliseconds: 300));
      h.api.result = scanResult(TerminalScanOutcome.alreadyCheckedIn);
      h.now = h.now.add(TerminalController.sameCodeFor);

      await scan(tester, h);
      expect(find.text('You’re already checked in'), findsOneWidget);
      expect(find.text('Checked in earlier'), findsOneWidget);
      await leave(tester);
    });

    testWidgets('a code still in front of the camera isn’t a second scan', (tester) async {
      final h = await open(tester);

      await scan(tester, h);
      h.controller.backToCamera();
      await tester.pump(const Duration(milliseconds: 300));
      await scan(tester, h);

      expect(h.api.scans, hasLength(1));
      await leave(tester);
    });

    testWidgets('a code that isn’t a Jitan QR: said on the camera screen, which stays', (tester) async {
      final h = await open(tester);
      h.api.failScan = refused(400, ApiErrorCode.qrNotRecognised);

      await scan(tester, h, 'a-supermarket-receipt');

      expect(find.text('That didn’t scan'), findsOneWidget);
      await tester.pump(TerminalController.noteFor);
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Hold your Jitan QR up to the camera'), findsOneWidget);
      await leave(tester);
    });

    testWidgets('a scan outside 05:00–19:00: see HR, with the hours (D52)', (tester) async {
      final h = await open(tester);
      h.api.failScan = refused(400, ApiErrorCode.outsideWorkingHours);

      await scan(tester, h);

      expect(find.text('We can’t register you here'), findsOneWidget);
      expect(find.text('Jitan registers from 05:00 to 19:00. Please see HR.'), findsOneWidget);
      expect(h.api.scans, hasLength(1), reason: 'a refusal is an answer: not sent again');
      await tester.tap(find.text('Back'));
      await tester.pump(const Duration(milliseconds: 300));
      await leave(tester);
    });

    testWidgets('an account problem and not being allowed look the same: ask HR', (tester) async {
      for (final code in [ApiErrorCode.employeeUnavailable, ApiErrorCode.scanNotAllowed]) {
        final h = await open(tester);
        h.api.failScan = refused(403, code);

        await scan(tester, h);

        expect(find.text('We can’t register you here'), findsOneWidget);
        await tester.tap(find.text('Back'));
        await tester.pump(const Duration(milliseconds: 300));
        await leave(tester);
      }
    });

    testWidgets('an answer lost once: the same scan sent again gives the result (review M11)', (tester) async {
      final h = await open(tester);
      h.api.loseScanAnswers = 1;

      await scan(tester, h);

      expect(h.api.scans, hasLength(2));
      expect(h.api.scans.last.at, h.api.scans.first.at);
      expect(find.text('Jitan can’t be reached'), findsNothing);
      await leave(tester);
    });

    testWidgets('no connection: the same scan is sent once more, then it says it may not be registered (D42, review M11)', (tester) async {
      final h = await open(tester);
      h.api.failScan = const ApiClientException.network('offline');

      await scan(tester, h);

      expect(h.api.scans, hasLength(2), reason: 'sent once more');
      expect(h.api.scans.last.at, h.api.scans.first.at, reason: 'the same moment, so the server knows it');
      expect(find.text('Jitan can’t be reached'), findsOneWidget);
      expect(find.text('Your scan may not be registered. Please try again in a moment.'), findsOneWidget);
      await tester.tap(find.text('Try again'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Hold your Jitan QR up to the camera'), findsOneWidget);
      await leave(tester);
    });

    testWidgets('a tablet with no connection at the start still shows the camera', (tester) async {
      tester.view.physicalSize = const Size(1024, 768);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final h = Harness(token: '1.secret');
      h.api.failMe = const ApiClientException.network('offline');

      await tester.pumpWidget(h.app());
      await tester.pump();
      await tester.pump();

      expect(find.text('Hold your Jitan QR up to the camera'), findsOneWidget);
      await leave(tester);
    });

    testWidgets('switched off by HR: says so, with no camera', (tester) async {
      tester.view.physicalSize = const Size(1024, 768);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final h = Harness(token: '1.secret');
      h.api.info_ = const TerminalInfo(id: 1, name: 'Almeco Reception', canScan: false);

      await tester.pumpWidget(h.app());
      await tester.pump();
      await tester.pump();

      expect(find.text('This terminal is switched off'), findsOneWidget);
      expect(h.read, isNull);
      await leave(tester);
    });
  });

  group('a later scan asks (product owner, 2026-12-18)', () {
    Future<Harness> asked(WidgetTester tester, {MyProject? project = towers}) async {
      final h = await open(tester);
      h.api.result = scanResult(TerminalScanOutcome.checkOutOrProject, project: project);
      await scan(tester, h);
      return h;
    }

    testWidgets('Check out, or change project? with who, what and since', (tester) async {
      await asked(tester);

      expect(find.text('Check out, or change project?'), findsOneWidget);
      expect(find.textContaining('Disan · on Cooling towers since '), findsOneWidget);
      expect(find.text('Check out'), findsOneWidget);
      expect(find.text('Change project'), findsOneWidget);
      expect(find.text('Or stop working on Cooling towers'), findsOneWidget);
      expect(find.text('If you don’t choose, you stay checked in.'), findsOneWidget);
      await leave(tester);
    });

    testWidgets('Check out sends the same scan again, as a check-out at the moment it was made', (tester) async {
      final h = await asked(tester);
      h.api.result = scanResult(TerminalScanOutcome.checkedOut);

      await tester.tap(find.text('Check out'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(h.api.scans, hasLength(2));
      final (first, answer) = (h.api.scans.first, h.api.scans.last);
      expect((answer.qrCode, answer.at, answer.checkOut), (first.qrCode, first.at, true));
      expect(first.checkOut, isFalse);
      expect(find.text('Checked out'), findsOneWidget);
      await leave(tester);
    });

    testWidgets('unanswered, nothing more is sent and the camera comes back', (tester) async {
      final h = await asked(tester);

      await tester.pump(TerminalController.choiceIdleFor);
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Hold your Jitan QR up to the camera'), findsOneWidget);
      expect((h.api.scans.length, h.api.switches.length), (1, 0), reason: 'they stay checked in');
      await leave(tester);
    });

    testWidgets('Change project opens their projects; Stop working on it keeps them checked in on none', (tester) async {
      final h = await asked(tester);
      await tester.tap(find.text('Change project'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('What are you working on?'), findsOneWidget);

      h.api.switched = scanResult(TerminalScanOutcome.checkedIn, project: null);
      await tester.tap(find.text('Stop working on it'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      final sent = h.api.switches.single;
      expect((sent.kind, sent.projectId, sent.qrCode), (ActivityKind.work, null, 'employee-qr'));
      expect(find.text('You’ve stopped working on'), findsOneWidget);
      expect(find.text('Cooling towers'), findsOneWidget);
      expect(find.text('at'), findsOneWidget);
      expect(find.text('09:42'), findsOneWidget);
      expect(find.text('You’re still checked in.'), findsOneWidget);
      await leave(tester);
    });

    testWidgets('someone on no project is asked to choose one, with nothing to stop', (tester) async {
      await asked(tester, project: null);

      expect(find.text('Check out, or choose a project?'), findsOneWidget);
      expect(find.text('Disan · checked in since 09:42, no project yet'), findsOneWidget);
      expect(find.text('Then your hours count on it'), findsOneWidget);

      await tester.tap(find.text('Choose a project'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('What are you working on?'), findsOneWidget);
      expect(find.text('Stop working on it'), findsNothing);
      await leave(tester);
    });
  });

  group('changing project', () {
    Future<Harness> choosing(WidgetTester tester) async {
      final h = await open(tester);
      await scan(tester, h);
      await tester.tap(find.text('Change'));
      await tester.pump(const Duration(milliseconds: 300));
      return h;
    }

    testWidgets('lists their projects and Transport, and stays until they choose', (tester) async {
      final h = await choosing(tester);

      expect(find.text('What are you working on?'), findsOneWidget);
      expect(find.text('Clean the workshop'), findsOneWidget);
      expect(find.text('Our workshop · Almeco'), findsOneWidget);
      expect(find.text('Transport'), findsOneWidget);
      expect(find.textContaining('Disan · on Cooling towers since '), findsOneWidget);
      expect(
        find.descendant(of: find.byType(ChooseProjectScreen), matching: find.text('Cooling towers')),
        findsNothing,
        reason: 'what they are on is the line and Keep, not a choice',
      );
      expect(find.text('Keep Cooling towers'), findsOneWidget);
      expect(find.text('No project'), findsOneWidget);

      await tester.pump(TerminalController.resultFor * 2);
      expect(find.text('What are you working on?'), findsOneWidget);
      expect(h.api.switches, isEmpty);
      await leave(tester);
    });

    testWidgets('a project switches at once and proves who it is for with the QR', (tester) async {
      final h = await choosing(tester);

      h.api.switched = scanResult(TerminalScanOutcome.checkedIn, project: workshop);
      await tester.tap(find.text('Clean the workshop'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      final sent = h.api.switches.single;
      expect((sent.kind, sent.projectId, sent.qrCode), (ActivityKind.internal, 2, 'employee-qr'));
      expect(find.text('You’re now working on'), findsOneWidget, reason: 'what the server stored, said back (Figma 1754:2)');
      expect(find.text('Clean the workshop'), findsOneWidget);
      expect(find.text('Our workshop · Almeco'), findsOneWidget);
      expect(find.text('from'), findsOneWidget);
      expect(find.text('09:42'), findsOneWidget);
      expect(find.text('Undo'), findsOneWidget);

      await tester.pump(TerminalController.projectResultFor);
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Hold your Jitan QR up to the camera'), findsOneWidget);
      await leave(tester);
    });

    testWidgets('Transport has no project', (tester) async {
      final h = await choosing(tester);

      h.api.switched = TerminalScanResult(
        outcome: TerminalScanOutcome.checkedIn,
        timeLocal: '09:43',
        firstName: 'Disan',
        current: CurrentActivity(kind: ActivityKind.transport, since: DateTime.utc(2026, 11, 2, 8, 43)),
        projects: const [towers],
      );
      await tester.tap(find.text('Transport'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect((h.api.switches.single.kind, h.api.switches.single.projectId), (ActivityKind.transport, null));
      expect(find.text('You’re now working on'), findsOneWidget);
      expect(find.text('Transport'), findsOneWidget);
      expect(find.text('09:43'), findsOneWidget);
      await leave(tester);
    });

    testWidgets('Keep changes nothing', (tester) async {
      final h = await choosing(tester);

      await tester.tap(find.text('Keep Cooling towers'));
      await tester.pump(const Duration(milliseconds: 300));

      expect(h.api.switches, isEmpty);
      await leave(tester);
    });

    testWidgets('the touched choice says Saving… until the server answers', (tester) async {
      final h = await choosing(tester);
      h.api.switched = scanResult(TerminalScanOutcome.checkedIn, project: workshop);
      final answer = h.api.holdSwitch = Completer<void>();

      await tester.tap(find.text('Clean the workshop'));
      await tester.pump();
      expect(find.text('Saving…'), findsOneWidget);
      expect(find.text('Our workshop · Almeco'), findsNothing);
      await tester.tap(find.text('Transport'), warnIfMissed: false);
      await tester.pump();
      expect(h.api.switches, hasLength(1), reason: 'nothing else can be chosen meanwhile');

      answer.complete();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Saving…'), findsNothing);
      await leave(tester);
    });

    testWidgets('Undo takes the switch back at its own moment, and asks again with what they are on (Figma 1824:137)', (tester) async {
      final h = await choosing(tester);
      h.api.switched = scanResult(TerminalScanOutcome.checkedIn, project: workshop);
      await tester.tap(find.text('Clean the workshop'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      h.api.undone = scanResult(TerminalScanOutcome.checkedIn);
      await tester.tap(find.text('Undo'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      final (made, undone) = (h.api.switches.single, h.api.undos.single);
      expect((undone.qrCode, undone.at), (made.qrCode, made.at));
      expect(find.text('What are you working on?'), findsOneWidget);
      expect(find.textContaining('Disan · on Cooling towers since '), findsOneWidget);
      expect(h.api.switches, hasLength(1), reason: 'nothing else is sent');

      await tester.pump(TerminalController.choiceIdleFor);
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Hold your Jitan QR up to the camera'), findsOneWidget);
      await leave(tester);
    });

    testWidgets('an Undo that fails says so and can be tapped again', (tester) async {
      final h = await choosing(tester);
      h.api.switched = scanResult(TerminalScanOutcome.checkedIn, project: workshop);
      await tester.tap(find.text('Clean the workshop'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      h.api.failUndo = const ApiClientException.network('offline');
      await tester.tap(find.text('Undo'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('That could not be saved. Try again.'), findsOneWidget);
      expect(find.text('Clean the workshop'), findsOneWidget);
      expect(find.text('Undo'), findsOneWidget);
      await leave(tester);
    });

    testWidgets('a switch that fails says so and stays', (tester) async {
      final h = await choosing(tester);
      h.api.failSwitch = const ApiClientException.network('offline');

      await tester.tap(find.text('Transport'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('That could not be saved. Try again.'), findsOneWidget);
      await leave(tester);
    });
  });

  group('another project', () {
    const roof = MyProject(id: 7, name: 'P-1050 Roof repairs', isClient: true, placeName: 'Mouscron');

    Future<Harness> newcomer(WidgetTester tester) async {
      final h = await open(tester);
      h.api.result = scanResult(TerminalScanOutcome.checkedIn, project: null, projects: const []);
      h.api.found = const [roof];
      await scan(tester, h);
      return h;
    }

    testWidgets('someone with no project yet is offered Choose, then Transport and the search (Figma 1824:103)', (tester) async {
      final h = await newcomer(tester);

      expect(find.text('No project yet'), findsOneWidget);
      expect(find.text('You’re working on'), findsNothing);
      expect(find.text('Change'), findsNothing);
      await tester.tap(find.text('Choose'));
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('What are you working on?'), findsOneWidget);
      expect(find.text('Transport'), findsOneWidget);
      expect(find.text('Search all projects'), findsOneWidget);
      expect(find.text('No project'), findsNothing, reason: 'nothing to stop');
      expect(find.text('Disan · checked in since 09:42, no project yet'), findsOneWidget);
      expect(find.text('Keep it as it is'), findsOneWidget);
      expect(h.api.searches, isEmpty, reason: 'nothing is searched until they ask');
      await leave(tester);
    });

    testWidgets('only their five most recent are cards; the others are found by searching', (tester) async {
      final h = await open(tester);
      h.api.result = scanResult(
        TerminalScanOutcome.checkedIn,
        projects: [towers, for (var i = 0; i < 6; i++) MyProject(id: 20 + i, name: 'Site $i', isClient: true)],
      );
      await scan(tester, h);
      await tester.tap(find.text('Change'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.textContaining('Site '), findsNWidgets(4));
      expect(find.text('Keep Cooling towers'), findsOneWidget);
      await leave(tester);
    });

    testWidgets('the search lists projects at once, searches when the typing pauses, and a tap switches with the QR (Figma 1824:155)', (tester) async {
      final h = await newcomer(tester);
      await tester.tap(find.text('Choose'));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('Search all projects'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Search by name or number'), findsOneWidget);
      expect(h.api.searches.single.search, '');
      expect(h.api.searches.single.qrCode, 'employee-qr');
      expect(find.text('P-1050 Roof repairs'), findsOneWidget);
      expect(find.text('Client site · Mouscron'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'ro');
      await tester.enterText(find.byType(TextField), ' roof ');
      await tester.pump(const Duration(milliseconds: 100));
      expect(h.api.searches, hasLength(1), reason: 'not on every letter');
      await tester.pump(TerminalController.searchAfter);
      await tester.pump();
      expect(h.api.searches.last.search, 'roof');
      expect(h.api.searches, hasLength(2));

      await tester.tap(find.text('P-1050 Roof repairs'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(h.api.switches.single.projectId, 7);
      expect(h.api.switches.single.kind, ActivityKind.clientOnSite);
      expect(h.api.switches.single.qrCode, 'employee-qr');
      expect(find.text('You’re now working on'), findsOneWidget, reason: 'says what was stored');
      await tester.pump(TerminalController.projectResultFor);
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Hold your Jitan QR up to the camera'), findsOneWidget);
      await leave(tester);
    });

    testWidgets('nothing found and a failed search say so; Cancel returns to their own projects', (tester) async {
      final h = await newcomer(tester);
      await tester.tap(find.text('Choose'));
      await tester.pump(const Duration(milliseconds: 300));
      h.api.found = const [];
      await tester.tap(find.text('Search all projects'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('No project found'), findsOneWidget);

      h.api.failProjects = const ApiClientException.network('offline');
      await tester.enterText(find.byType(TextField), 'x');
      await tester.pump(TerminalController.searchAfter);
      await tester.pump();
      expect(find.text('That could not be loaded. Try again.'), findsOneWidget);

      await tester.tap(find.text('Cancel'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('What are you working on?'), findsOneWidget);
      await leave(tester);
    });

    testWidgets('a search left alone goes back to the camera, so no name stays on a shared tablet', (tester) async {
      final h = await newcomer(tester);
      await tester.tap(find.text('Choose'));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('Search all projects'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 20));
      await tester.enterText(find.byType(TextField), 'r');
      await tester.pump(const Duration(seconds: 20));
      expect(find.byType(TextField), findsOneWidget, reason: 'typing starts the wait again');

      await tester.pump(TerminalController.searchIdleFor);
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Hold your Jitan QR up to the camera'), findsOneWidget);
      expect(h.api.switches, isEmpty);
      await leave(tester);
    });
  });

  group('fits the tablet', () {
    for (final size in [const Size(1024, 768), const Size(1280, 800), const Size(800, 600), const Size(1920, 1200), const Size(800, 1280)]) {
      testWidgets('every screen at ${size.width.toInt()}×${size.height.toInt()}', (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        final h = Harness(token: '1.secret');
        await tester.pumpWidget(h.app());
        await tester.pump();
        await tester.pump();
        expect(tester.takeException(), isNull, reason: 'home');

        await scan(tester, h);
        expect(tester.takeException(), isNull, reason: 'checked in');

        h.controller.backToCamera();
        await tester.pump(const Duration(milliseconds: 300));
        h.api.result = scanResult(TerminalScanOutcome.checkOutOrProject);
        h.now = h.now.add(TerminalController.sameCodeFor);
        await scan(tester, h);
        expect(tester.takeException(), isNull, reason: 'asked');

        await tester.tap(find.text('Change project'));
        await tester.pump(const Duration(milliseconds: 300));
        expect(tester.takeException(), isNull, reason: 'choose');

        await tester.tap(find.text('Search all projects'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(tester.takeException(), isNull, reason: 'search');
        tester.view.viewInsets = FakeViewPadding(bottom: size.height * 0.42);
        await tester.pump();
        expect(tester.takeException(), isNull, reason: 'search with the keyboard up');
        expect(find.text('Cancel').hitTestable(), findsOneWidget, reason: 'Cancel stays above the keyboard');
        tester.view.resetViewInsets();
        await leave(tester);

        final connecting = Harness();
        await tester.pumpWidget(connecting.app());
        await tester.pump();
        await tester.pump();
        expect(tester.takeException(), isNull, reason: 'connect');
        await leave(tester);
      });
    }
  });
}
