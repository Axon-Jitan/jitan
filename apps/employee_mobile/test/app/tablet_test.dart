import 'package:employee_mobile/src/app/employee_app.dart';
import 'package:employee_mobile/src/today/today_widgets.dart';
import 'package:employee_mobile/src/widgets/employee_nav_rail.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_jitan_server.dart';

/// The employee app on a tablet (Figma `1919:81`, product owner 2026-12-22):
/// held sideways the tab bar is a rail and Home has today beside it; held
/// upright the tab bar stays at the bottom and today follows Home. On a
/// phone nothing changes.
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

  Future<void> startApp(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(EmployeeApp(services: h.services));
    await settle(tester);
  }

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.ensureVisible(find.text(text).first);
    await tester.tap(find.text(text).first);
    await settle(tester);
  }

  testWidgets('sideways: the tabs on a rail, Home beside today and the week', (tester) async {
    await startApp(tester, const Size(1280, 800));
    expect(find.byType(EmployeeNavRail), findsOneWidget);
    expect(find.byType(EmployeeNavBar), findsNothing);
    expect(find.text('This week'), findsOneWidget, reason: 'beside Home, not under it');
    expect(tester.getTopLeft(find.text('This week')).dx, greaterThan(640));

    await tap(tester, 'Start work');
    expect(find.textContaining('You’re working'), findsOneWidget);
    expect(find.text('Today'), findsOneWidget);
    expect(find.text('Started'), findsOneWidget, reason: 'today’s timeline beside Home');
    expect(tester.getTopLeft(find.text('Started')).dx, greaterThan(640));

    await tap(tester, 'Period');
    expect(find.byType(EmployeeNavRail), findsOneWidget, reason: 'the rail stays');
    expect(find.text('October 2026'), findsOneWidget, reason: 'the month on the left');
    expect(find.text('Thursday 22 October'), findsOneWidget, reason: 'today beside it');
    expect(tester.getTopLeft(find.text('Thursday 22 October')).dx, greaterThan(640));

    // A day in the calendar shows beside the month; no page opens over it.
    await tester.tap(find.text('20').first);
    await settle(tester);
    expect(find.text('Tuesday 20 October'), findsOneWidget);
    expect(find.text('October 2026'), findsOneWidget, reason: 'the month stays');
  });

  testWidgets('upright: the tab bar at the bottom, a centred column, today under Home', (tester) async {
    await startApp(tester, const Size(800, 1280));
    expect(find.byType(EmployeeNavRail), findsNothing);
    expect(find.byType(EmployeeNavBar), findsOneWidget);
    expect(tester.getSize(find.byType(EmployeeNavBar)).width, lessThanOrEqualTo(520), reason: 'not stretched across');

    await tap(tester, 'Start work');
    expect(find.text('Started'), findsOneWidget);
    expect(tester.getTopLeft(find.text('Started')).dy, greaterThan(tester.getTopLeft(find.textContaining('You’re working')).dy));
  });

  testWidgets('a phone keeps its tab bar and shows no timeline on Home', (tester) async {
    await startApp(tester, const Size(390, 844));
    expect(find.byType(EmployeeNavBar), findsOneWidget);
    expect(find.byType(EmployeeNavRail), findsNothing);
    await tap(tester, 'Start work');
    expect(find.text('Started'), findsNothing);
  });

  testWidgets('sign-in on a tablet is a short centred column, its button under the fields', (tester) async {
    h.store.values
      ..clear()
      ..['device.signedInBefore'] = 'true';
    await startApp(tester, const Size(1280, 800));
    final rect = tester.getRect(find.widgetWithText(FilledButton, 'Sign in'));
    expect(rect.width, lessThanOrEqualTo(520));
    expect(rect.center.dx, closeTo(640, 2), reason: 'centred');
    expect(rect.bottom, lessThan(800 - 60), reason: 'not at the foot of the screen');
  });
}
