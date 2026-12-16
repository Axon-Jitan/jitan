import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jitan_api_client/jitan_api_client.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:terminal/src/flow/terminal_controller.dart';

import 'support/fakes.dart';

/// Visitors at the tablet (Figma `1757:2`).
void main() {
  Future<Harness> open(WidgetTester tester, {TerminalInfo terminal = reception, Size size = const Size(1024, 768)}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final h = Harness(token: '1.secret');
    h.api.info_ = terminal;
    await tester.pumpWidget(h.app());
    await tester.pump();
    await tester.pump();
    return h;
  }

  Future<void> leave(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  }

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.tap(find.text(text));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  }

  Future<void> type(WidgetTester tester, int field, String text) async {
    await tester.enterText(find.byType(TextField).at(field), text);
    await tester.pump();
  }

  /// To "Who are you visiting?", with the first step filled in.
  Future<void> toSecondStep(WidgetTester tester) async {
    await tap(tester, 'I’m a visitor');
    await tap(tester, 'I’m arriving');
    await type(tester, 0, '  Sarah Johnson ');
    await type(tester, 1, '0470 12 34 56');
    await tap(tester, 'Continue');
  }

  testWidgets('only a terminal that takes visitors offers it', (tester) async {
    await open(tester, terminal: info);
    expect(find.text('Hold your Jitan QR up to the camera'), findsOneWidget);
    expect(find.text('I’m a visitor'), findsNothing);
    await leave(tester);

    await open(tester);
    expect(find.text('I’m a visitor'), findsOneWidget);
    await leave(tester);
  });

  testWidgets('a visitor arrives in two short steps, and is welcomed by name', (tester) async {
    final h = await open(tester);
    await tap(tester, 'I’m a visitor');
    expect(find.text('Are you arriving or leaving?'), findsOneWidget);
    await tap(tester, 'I’m arriving');
    expect(find.text('Who are you?'), findsOneWidget);
    expect(find.text('Step 1 of 2'), findsOneWidget);

    await tap(tester, 'Continue');
    expect(find.text('Enter your name'), findsOneWidget);
    expect(find.text('Enter your phone number'), findsOneWidget);
    expect(find.text('Who are you?'), findsOneWidget, reason: 'stays on the step');

    await type(tester, 0, '  Sarah Johnson ');
    await type(tester, 1, '0470 12 34 56');
    await type(tester, 2, 'Coolair');
    await tap(tester, 'Continue');
    expect(find.text('Who are you visiting?'), findsOneWidget);
    expect(find.text('Step 2 of 2'), findsOneWidget);

    await tap(tester, 'Check in');
    expect(find.text('Enter who you’re visiting'), findsOneWidget);
    expect(h.api.visitorsIn, isEmpty);

    await type(tester, 0, 'Kevin De Vos');
    await tap(tester, 'Check in');

    final sent = h.api.visitorsIn.single;
    expect((sent.name, sent.phone, sent.host, sent.company, sent.plate), ('Sarah Johnson', '0470 12 34 56', 'Kevin De Vos', 'Coolair', null));
    expect(sent.at, h.now.toUtc());
    expect(find.text('Welcome, Sarah'), findsOneWidget);
    expect(find.text('Checked in'), findsOneWidget);
    expect(find.text('09:48'), findsOneWidget);
    expect(find.text('You’re visiting'), findsOneWidget);
    expect(find.text('Kevin De Vos'), findsOneWidget);

    await tester.pump(TerminalController.resultFor);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Hold your Jitan QR up to the camera'), findsOneWidget);
    await leave(tester);
  });

  testWidgets('Back on the second step keeps what was typed on the first', (tester) async {
    await open(tester);
    await toSecondStep(tester);

    await tap(tester, 'Back');

    expect(find.text('Who are you?'), findsOneWidget);
    expect(find.text('0470 12 34 56'), findsOneWidget);
    await tap(tester, 'Back');
    expect(find.text('Are you arriving or leaving?'), findsOneWidget);
    await leave(tester);
  });

  testWidgets('a field the server refuses is marked on its own step', (tester) async {
    final h = await open(tester);
    await toSecondStep(tester);
    await type(tester, 0, 'Kevin De Vos');
    h.api.failVisitorIn = ApiClientException.server(
      400,
      const ApiError(code: ApiErrorCode.validationFailed, message: 'x', field: VisitCheckInRequest.fieldPhone),
    );

    await tap(tester, 'Check in');

    expect(find.text('Who are you?'), findsOneWidget);
    expect(find.text('Enter your phone number'), findsOneWidget);
    expect(find.text('Welcome, Sarah'), findsNothing);
    await leave(tester);
  });

  testWidgets('a check-in whose answer is lost is sent once more; one that fails says so and stays', (tester) async {
    final h = await open(tester);
    await toSecondStep(tester);
    await type(tester, 0, 'Kevin De Vos');
    h.api.failVisitorIn = const ApiClientException.network('offline');

    await tap(tester, 'Check in');

    expect(h.api.visitorsIn, hasLength(2));
    expect(find.text('That could not be saved. Try again.'), findsOneWidget);
    expect(find.text('Who are you visiting?'), findsOneWidget);

    h.api
      ..failVisitorIn = null
      ..loseVisitorAnswers = 1;
    await tap(tester, 'Check in');

    expect(h.api.visitorsIn, hasLength(4));
    expect(h.api.visitorsIn[3].at, h.api.visitorsIn[2].at, reason: 'the very same check-in');
    expect(find.text('Welcome, Sarah'), findsOneWidget);
    await leave(tester);
  });

  testWidgets('a visitor leaves with the phone number they gave', (tester) async {
    final h = await open(tester);
    await tap(tester, 'I’m a visitor');
    await tap(tester, 'I’m leaving');
    expect(find.text('Leaving?'), findsOneWidget);

    await type(tester, 0, '0470');
    await tester.pump(TerminalController.searchAfter);
    expect(h.api.visitorFinds, isEmpty, reason: 'not a whole number yet');

    await type(tester, 0, '0470 12 34 56');
    await tester.pump(TerminalController.searchAfter);
    await tester.pump();
    expect(h.api.visitorFinds.single.phone, '0470 12 34 56');
    expect(find.text('Sarah Johnson'), findsOneWidget);
    expect(find.text('Visiting Kevin De Vos · here since 09:48'), findsOneWidget);

    await tap(tester, 'Check out');

    final sent = h.api.visitorsOut.single;
    expect((sent.visitId, sent.phone), (7, '0470 12 34 56'));
    expect(find.text('Goodbye, Sarah'), findsOneWidget);
    expect(find.text('Checked out'), findsOneWidget);
    expect(find.text('11:20'), findsOneWidget);

    await tester.pump(TerminalController.resultFor);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Hold your Jitan QR up to the camera'), findsOneWidget);
    await leave(tester);
  });

  testWidgets('a number nobody gave finds no visit, and says so', (tester) async {
    final h = await open(tester);
    h.api.openVisits = const [];
    await tap(tester, 'I’m a visitor');
    await tap(tester, 'I’m leaving');

    await type(tester, 0, '0499 00 00 00');
    await tester.pump(TerminalController.searchAfter);
    await tester.pump();

    expect(find.text('No visit with this number'), findsOneWidget);
    expect(find.text('Check out'), findsNothing);
    await leave(tester);
  });

  testWidgets('a visitor’s screen left alone goes back to the camera', (tester) async {
    await open(tester);
    await tap(tester, 'I’m a visitor');
    await tap(tester, 'I’m arriving');
    await type(tester, 0, 'Sarah Johnson');

    await tester.pump(TerminalController.visitorIdleFor - const Duration(seconds: 1));
    expect(find.text('Who are you?'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Hold your Jitan QR up to the camera'), findsOneWidget);
    expect(find.text('Sarah Johnson'), findsNothing);
    await leave(tester);
  });

  for (final size in const [Size(1024, 768), Size(1280, 800), Size(2560, 1600), Size(800, 1280)]) {
    testWidgets('every visitor screen fits ${size.width.toInt()}×${size.height.toInt()}', (tester) async {
      await open(tester, size: size);
      await tap(tester, 'I’m a visitor');
      await tap(tester, 'I’m arriving');
      await tap(tester, 'Continue');
      await type(tester, 0, 'Sarah Johnson');
      await type(tester, 1, '0470 12 34 56');
      await tap(tester, 'Continue');
      await tap(tester, 'Check in');
      await type(tester, 0, 'Kevin De Vos');
      await tap(tester, 'Check in');
      expect(find.text('Welcome, Sarah'), findsOneWidget);
      await tester.pump(TerminalController.resultFor);
      await tester.pump(const Duration(milliseconds: 300));

      await tap(tester, 'I’m a visitor');
      await tap(tester, 'I’m leaving');
      await type(tester, 0, '0470 12 34 56');
      await tester.pump(TerminalController.searchAfter);
      await tester.pump();
      await tap(tester, 'Check out');
      expect(find.text('Goodbye, Sarah'), findsOneWidget);
      await leave(tester);
    });
  }
}
