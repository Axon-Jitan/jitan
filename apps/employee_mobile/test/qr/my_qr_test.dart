import 'package:employee_mobile/src/app/employee_app.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../support/fake_jitan_server.dart';

/// My QR (Figma 50:67): the Terminal QR from the bar.
void main() {
  late TestHarness h;

  setUp(() {
    h = TestHarness(clock: () => DateTime(2026, 10, 22, 9));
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

  Future<void> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(EmployeeApp(services: h.services));
    await settle(tester);
    await tester.tap(find.text('QR'));
    await settle(tester);
  }

  testWidgets('the QR tab shows the Terminal QR, fetched with the session, never stored', (tester) async {
    await open(tester);

    expect(find.text('My QR'), findsOneWidget);
    final line = tester.widget<Text>(find.textContaining('Show it at a Jitan Terminal')).data!;
    expect(
      line,
      isIn(const [
        'Show it at a Jitan Terminal to start your day.',
        'Show it at a Jitan Terminal to finish your day.',
        'Show it at a Jitan Terminal when you arrive and when you leave.',
      ]),
    );
    expect(find.text('Disan Ssebowa'), findsOneWidget);
    expect(find.text('Employee code SBW'), findsOneWidget);
    expect(tester.widget<JitanQrCode>(find.byType(JitanQrCode)).data, terminalQr);
    expect(find.text(terminalQr), findsNothing, reason: 'shown only as a QR');
    // On a white face from margin to margin, the QR inside its quiet zone
    // (Figma 1872:2).
    final qr = tester.getRect(find.byType(JitanQrCode));
    expect(qr.size, const Size(286, 286), reason: 'as large as Figma draws it');
    final face = tester.getRect(find.ancestor(of: find.byType(JitanQrCode), matching: find.byType(Container)).first);
    expect((face.size, face.left), (const Size(342, 342), 24));
    expect(qr.center, face.center);
    // Whose it is stands centred under it, and the two sit in the middle
    // of the room: as much space above the face as under the code.
    final code = tester.getRect(find.text('Employee code SBW'));
    expect(code.center.dx, moreOrLessEquals(face.center.dx, epsilon: 1));
    expect(code.top, greaterThan(face.bottom));
    final above = face.top - tester.getRect(find.textContaining('Show it at a Jitan Terminal')).bottom;
    final below = tester.getRect(find.text('Home')).top - code.bottom;
    expect(below, lessThan(above + 60), reason: 'no empty block under the employee code');
    expect(h.server.requestsTo('/me/terminal-qr').single.headers['authorization'], 'Bearer stored-token');
    expect(h.store.values.values, isNot(contains(terminalQr)), reason: 'never kept on the phone');
  });

  testWidgets('an account without a QR says to ask HR', (tester) async {
    h.server.myTerminalQr = null;
    await open(tester);
    expect(find.text('You don’t have a QR yet'), findsOneWidget);
    expect(find.text('Ask HR to create one for you. Until then, register your time in the app.'), findsOneWidget);
    expect(find.byType(JitanQrCode), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a QR that can’t be loaded: Try again fetches it once more', (tester) async {
    h.server.dropNext.add('/me/terminal-qr');
    await open(tester);
    expect(find.text('Your QR couldn’t be loaded'), findsOneWidget);

    await tester.tap(find.text('Try again'));
    await settle(tester);
    expect(tester.widget<JitanQrCode>(find.byType(JitanQrCode)).data, terminalQr);
  });

  testWidgets('My QR fits a small phone (320 × 568) without overflowing', (tester) async {
    tester.view.physicalSize = const Size(640, 1136);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(EmployeeApp(services: h.services));
    await settle(tester);
    await tester.tap(find.text('QR'));
    await settle(tester);
    expect(find.byType(JitanQrCode), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
