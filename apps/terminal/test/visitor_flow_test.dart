import 'dart:convert';

import 'package:flutter/foundation.dart';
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

  /// From "Who are you visiting?" with the host typed, past the photo.
  Future<void> checkIn(WidgetTester tester, {String photo = 'Skip'}) async {
    await tap(tester, 'Continue');
    await tap(tester, photo);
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

  testWidgets('a visitor arrives in three short steps, leaves a photo, and is welcomed by name', (tester) async {
    final h = await open(tester);
    await tap(tester, 'I’m a visitor');
    expect(find.text('Are you arriving or leaving?'), findsOneWidget);
    await tap(tester, 'I’m arriving');
    expect(find.text('Who are you?'), findsOneWidget);
    expect(find.text('Step 1 of 3'), findsOneWidget);

    await tap(tester, 'Continue');
    expect(find.text('Enter your name'), findsOneWidget);
    expect(find.text('Enter your phone number'), findsOneWidget);
    expect(find.text('Who are you?'), findsOneWidget, reason: 'stays on the step');

    await type(tester, 0, '  Sarah Johnson ');
    await type(tester, 1, '0470 12 34 56');
    await type(tester, 2, 'Coolair');
    await tap(tester, 'Continue');
    expect(find.text('Who are you visiting?'), findsOneWidget);
    expect(find.text('Step 2 of 3'), findsOneWidget);

    await tap(tester, 'Continue');
    expect(find.text('Enter who you’re visiting'), findsOneWidget);

    await type(tester, 0, 'Kevin De Vos');
    await tap(tester, 'Continue');
    expect(find.text('A photo for reception'), findsOneWidget);
    expect(find.text('Step 3 of 3'), findsOneWidget);
    expect(find.text('So reception knows who you are. You can skip this.'), findsOneWidget);
    expect(h.api.visitorsIn, isEmpty);

    await tap(tester, 'Take photo');

    final sent = h.api.visitorsIn.single;
    expect(sent.photo, base64Encode(h.photo!));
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

  testWidgets('Skip checks in without a photo; Back goes to who they are visiting', (tester) async {
    final h = await open(tester);
    await toSecondStep(tester);
    await type(tester, 0, 'Kevin De Vos');
    await tap(tester, 'Continue');

    await tap(tester, 'Back');
    expect(find.text('Who are you visiting?'), findsOneWidget);
    expect(find.text('Kevin De Vos'), findsOneWidget);

    await checkIn(tester);

    expect(h.api.visitorsIn.single.photo, isNull);
    expect(find.text('Welcome, Sarah'), findsOneWidget);
    await leave(tester);
  });

  testWidgets('a photo the camera can’t take, or the server refuses, says so on the photo step', (tester) async {
    final h = await open(tester);
    await toSecondStep(tester);
    await type(tester, 0, 'Kevin De Vos');
    await tap(tester, 'Continue');
    h.photo = null;

    await tap(tester, 'Take photo');

    expect(h.api.visitorsIn, isEmpty);
    expect(find.text('The photo couldn’t be taken. Try again, or skip it.'), findsOneWidget);

    h.photo = Uint8List.fromList([0xFF, 0xD8, 0xFF, 9]);
    h.api.failVisitorIn = ApiClientException.server(
      400,
      const ApiError(code: ApiErrorCode.validationFailed, message: 'x', field: VisitCheckInRequest.fieldPhoto),
    );
    await tap(tester, 'Take photo');

    expect(find.text('A photo for reception'), findsOneWidget);
    expect(find.text('The photo couldn’t be taken. Try again, or skip it.'), findsOneWidget);

    h.api.failVisitorIn = null;
    await tap(tester, 'Skip');
    expect(h.api.visitorsIn.last.photo, isNull);
    expect(find.text('Welcome, Sarah'), findsOneWidget);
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

    await checkIn(tester);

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

    await checkIn(tester);

    expect(h.api.visitorsIn, hasLength(2));
    expect(find.text('That could not be saved. Try again.'), findsOneWidget);
    expect(find.text('A photo for reception'), findsOneWidget);

    h.api
      ..failVisitorIn = null
      ..loseVisitorAnswers = 1;
    await tap(tester, 'Skip');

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
      await tap(tester, 'Continue');
      await type(tester, 0, 'Kevin De Vos');
      await tap(tester, 'Continue');
      expect(find.text('A photo for reception'), findsOneWidget);
      await tap(tester, 'Take photo');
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
