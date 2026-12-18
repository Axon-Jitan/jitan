import 'package:admin_web/src/customise/customise_panel.dart';
import 'package:admin_web/src/reports/report_column.dart';
import 'package:admin_web/src/reports/reports_screen.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jitan_api_client/jitan_api_client.dart';
import 'package:jitan_core/jitan_core.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../support/fake_companies_api.dart';
import '../support/fake_reports.dart';

HoursReportDay _on(int day, TimeRecordStatus status) => HoursReportDay(date: DateTime.utc(2026, 10, day), status: status);

/// Fabian: five days with something to show, two of them late, travel and
/// time away, in Almeco, Blue collar.
final _fabian = HoursReportEmployee(
  employeeId: 2,
  firstName: 'Fabian',
  lastName: 'Peeters',
  code: 'FPT',
  plannedMinutes: 9600,
  registeredMinutes: 8460,
  daysToReview: 2,
  days: [
    _on(22, TimeRecordStatus.noRegistration),
    _on(21, TimeRecordStatus.missingFinish),
    _on(20, TimeRecordStatus.corrected),
    _on(19, TimeRecordStatus.complete),
    _on(15, TimeRecordStatus.complete),
    _on(12, TimeRecordStatus.nonWork),
  ],
  trips: 3,
  distanceMetres: 52000,
  tripsWithoutDistance: 1,
  travelMinutes: 95,
  daysLate: 2,
  awayMinutes: 50,
  companyIds: const [7],
  groups: const ['Blue collar'],
);

Future<void> _pump(WidgetTester tester, SessionStore store) async {
  tester.view.physicalSize = const Size(1600, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final companies = FakeCompaniesApi();
  await tester.pumpWidget(
    TranslationScope(
      translations: Translations.english(),
      child: MaterialApp(
        theme: JitanTheme.web(),
        home: Scaffold(
          body: ReportsScreen(
            api: FakeReportsApi()..employees = [_fabian, reportEmployee(1, 'Kevin', 'De Vos', 'KDV')],
            companiesApi: companies,
            store: store,
            today: () => DateTime(2026, 10, 23),
          ),
        ),
      ),
    ),
  );
  companies.succeed([company(7, 'Almeco')]);
  await tester.pumpAndSettle();
}

Finder _toggleOf(String name) => find.descendant(
  of: find.ancestor(of: find.text(name).last, matching: find.byType(MergeSemantics)).first,
  matching: find.byType(JitanToggle),
);

Future<void> _switch(WidgetTester tester, String name) async {
  await tester.ensureVisible(_toggleOf(name));
  await tester.tap(_toggleOf(name));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Customise lists every column under its heading (Figma 1807:1713)', (tester) async {
    await _pump(tester, MemorySessionStore());
    await tester.tap(find.text('Customise'));
    await tester.pumpAndSettle();

    final panel = find.byWidgetPredicate((w) => w is CustomisePanel);
    expect(find.text('Customise Reports'), findsOneWidget);
    for (final name in [
      'Shown', 'Employee', 'Planned', 'Worked', 'Difference', 'Kilometres', 'To review',
      'Days', 'Days worked', 'Days late', 'Days with no registration', 'Days missing a finish', 'Corrected days',
      'Travel', 'Travel time', 'Trips', 'Trips without distance', 'Kilometres unknown', 'Time away',
      'Who', 'Company', 'Group',
    ]) {
      expect(find.descendant(of: panel, matching: find.text(name)), findsOneWidget, reason: name);
    }
  });

  testWidgets('the columns switched on count the server’s days; this browser keeps them', (tester) async {
    final store = MemorySessionStore();
    await _pump(tester, store);
    await tester.tap(find.text('Customise'));
    await tester.pumpAndSettle();
    for (final name in [
      'Days worked', 'Days late', 'Days with no registration', 'Days missing a finish', 'Corrected days',
      'Travel time', 'Trips', 'Trips without distance', 'Time away', 'Company', 'Group',
    ]) {
      await _switch(tester, name);
    }
    await _switch(tester, 'Difference');
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();

    expect(find.text('Difference'), findsNothing);
    expect(store.read('jitan.reports.columns'),
        'planned,worked,daysWorked,daysLate,noRegistration,missingFinish,corrected,travel,trips,kilometres,tripsUnknown,away,company,group,toReview');
    for (final text in ['4', '2', '1h 35m', '3', '52 km', '50m', 'Almeco', 'Blue collar']) {
      expect(find.text(text), findsWidgets, reason: text);
    }
    expect(find.text('1h 35m'), findsOneWidget, reason: 'travel time');
    expect(find.text('Blue collar'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await _pump(tester, store);
    expect(find.text('Blue collar'), findsOneWidget, reason: 'still on in this browser');
  });

  testWidgets('with every column on, Employee stays and the others slide sideways together (product owner, 2026-12-18)', (tester) async {
    final store = MemorySessionStore()..write('jitan.reports.columns', ReportColumn.values.map((c) => c.name).join(','));
    await _pump(tester, store);

    expect(tester.widget<JitanSideScrollBar>(find.byType(JitanSideScrollBar)).controller.scrolls, isTrue);
    final nameAt = tester.getTopLeft(find.textContaining('Fabian Peeters', findRichText: true)).dx;
    final groupAt = tester.getTopLeft(find.text('Blue collar')).dx;

    final pointer = TestPointer(1, PointerDeviceKind.trackpad);
    await tester.sendEventToBinding(pointer.hover(tester.getCenter(find.textContaining('Fabian Peeters', findRichText: true))));
    await tester.sendEventToBinding(pointer.scroll(const Offset(250, 0)));
    await tester.pump();

    expect(tester.getTopLeft(find.textContaining('Fabian Peeters', findRichText: true)).dx, nameAt, reason: 'Employee stays in place');
    expect(tester.getTopLeft(find.text('Blue collar')).dx, groupAt - 250);
  });
}
