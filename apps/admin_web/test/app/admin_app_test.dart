import 'package:admin_web/src/app/admin_app.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jitan_core/jitan_core.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../support/fake_visitors.dart';
import '../support/test_services.dart';

void main() {
  void useDesktopSize(WidgetTester tester) {
    tester.view.physicalSize = const Size(1440, 1024);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  Widget app(TestServices fakes, {String? initialLocation}) => TranslationScope(
        translations: Translations.english(),
        child: AdminApp(services: fakes.services, initialLocation: initialLocation),
      );

  testWidgets('opens on the Dashboard with the sidebar showing it as selected', (tester) async {
    useDesktopSize(tester);
    final fakes = TestServices();

    await tester.pumpWidget(app(fakes));
    await tester.pump();

    expect(find.text('jitan.'), findsOneWidget);
    final items = tester.widgetList<JitanNavItem>(find.byType(JitanNavItem)).toList();
    expect(items.map((i) => (i.label, i.selected)), [('Dashboard', true), ('Companies', false), ('Employees', false), ('Locations', false), ('Terminals', false), ('Groups', false), ('Projects', false), ('Time records', false), ('Reports', false)]);
    expect(fakes.dashboard.calls, hasLength(1), reason: 'the page loads on open');
  });

  testWidgets('the sidebar lists only built pages (no dead navigation)', (tester) async {
    useDesktopSize(tester);

    await tester.pumpWidget(app(TestServices()));
    await tester.pump();

    expect(find.byType(JitanNavItem), findsNWidgets(9));
    for (final unbuilt in ['Exceptions', 'Visitors']) {
      expect(find.text(unbuilt), findsNothing, reason: unbuilt);
    }
  });

  testWidgets('Visitors is in the menu only where the server has visitors, and opens its page (GAP-10)', (tester) async {
    useDesktopSize(tester);
    final fakes = TestServices(offersVisitors: true)..visitors.visits = [visit(day: TimeRecordDay.dateText(DateTime.now()))];

    await tester.pumpWidget(app(fakes));
    await tester.pump();
    await tester.pump();

    expect(find.byType(JitanNavItem), findsNWidgets(10));
    await tester.tap(find.widgetWithText(JitanNavItem, 'Visitors'));
    await tester.pumpAndSettle();
    expect(find.text('Sarah Johnson'), findsOneWidget);
    expect(find.text('Kevin De Vos'), findsOneWidget);
  });

  testWidgets('there is no Schedules page: work hours are set on a group (product owner, 2026-12-16)', (tester) async {
    useDesktopSize(tester);

    await tester.pumpWidget(app(TestServices()));
    await tester.pump();

    expect(find.widgetWithText(JitanNavItem, 'Schedules'), findsNothing);
  });

  testWidgets('navigates to Employees from the sidebar', (tester) async {
    useDesktopSize(tester);

    await tester.pumpWidget(app(TestServices()));
    await tester.pump();
    await tester.tap(find.widgetWithText(JitanNavItem, 'Employees'));
    await tester.pump();
    await tester.pump();

    expect(find.text('Search name or code'), findsOneWidget);
  });

  testWidgets('Employees lists every company\'s employees until a company is chosen; nothing is chosen for HR', (tester) async {
    useDesktopSize(tester);
    final services = TestServices();

    await tester.pumpWidget(app(services, initialLocation: '/employees'));
    await tester.pump();

    expect(find.text('All companies'), findsOneWidget, reason: 'the filter shows every company');
    expect(services.employees.calls, [(-1, '')]);
  });

  testWidgets('an unknown URL lands on the Dashboard', (tester) async {
    useDesktopSize(tester);

    await tester.pumpWidget(app(TestServices(), initialLocation: '/nope'));
    await tester.pump();
    await tester.pump();

    expect(find.text('Worked vs planned'), findsOneWidget);
  });

  testWidgets('a narrow window moves the sidebar into a drawer', (tester) async {
    tester.view.physicalSize = const Size(700, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(app(TestServices()));
    await tester.pump();

    expect(find.byType(JitanNavItem), findsNothing);
    await tester.tap(find.byTooltip('Open navigation menu'));
    // Not pumpAndSettle: the page's loading spinner animates indefinitely.
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(JitanNavItem), findsNWidgets(9));
  });
}
