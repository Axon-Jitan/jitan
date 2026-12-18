import 'package:admin_web/src/customise/customise_panel.dart';
import 'package:admin_web/src/time_records/time_record_column.dart';
import 'package:admin_web/src/time_records/time_records_screen.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jitan_api_client/jitan_api_client.dart';
import 'package:jitan_core/jitan_core.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../support/fake_companies_api.dart';
import '../support/fake_time_records_api.dart';

/// Thursday 22 October 2026.
DateTime _today() => DateTime(2026, 10, 22, 15);

/// Wednesday: in at 08:20 (late by 20), out at 16:00 (left 30 early), on
/// Roof repairs, 30 minutes under the plan.
final _day = recordDay(
  2,
  'Kevin',
  'De Vos',
  'KDV',
  DateTime.utc(2026, 10, 21),
  TimeRecordStatus.complete,
  start: recordTime('08:20', rounded: '08:30'),
  finish: recordTime('16:00', rounded: '16:00', method: TimeRecordMethod.manual, byHand: true, reason: 'Forgot'),
  companyIds: const [7, 8],
  plannedStart: '08:00',
  plannedFinish: '16:30',
).copyWith(
  workedMinutes: 450,
  plannedMinutes: 480,
  lateMinutes: 20,
  leftEarlyMinutes: 30,
  projectName: 'Roof repairs',
  groups: const ['Blue collar'],
);

Future<FakeTimeRecordsApi> _pump(WidgetTester tester, SessionStore store) async {
  tester.view.physicalSize = const Size(1600, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final api = FakeTimeRecordsApi();
  final companies = FakeCompaniesApi();
  await tester.pumpWidget(
    TranslationScope(
      translations: Translations.english(),
      child: MaterialApp(
        theme: JitanTheme.web(),
        home: Scaffold(body: TimeRecordsScreen(api: api, companiesApi: companies, today: _today, store: store)),
      ),
    ),
  );
  companies.succeed([company(7, 'Almeco'), company(8, 'PCA')]);
  api.succeed([_day]);
  await tester.pumpAndSettle();
  return api;
}

Future<void> _openCustomise(WidgetTester tester) async {
  await tester.tap(find.text('Customise'));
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
  testWidgets('Customise lists every column under its heading; Employee always shown (Figma 1807:2)', (tester) async {
    await _pump(tester, MemorySessionStore());
    await _openCustomise(tester);

    final panel = find.byWidgetPredicate((w) => w is CustomisePanel);
    expect(find.text('Customise Time records'), findsOneWidget);
    expect(find.text('Choose the columns you see. Kept in this browser.'), findsOneWidget);
    for (final name in [
      'Shown', 'Employee', 'Counted', 'Worked', 'Status',
      'Times', 'Actual times', 'Planned', 'Late or left early', 'Over or under plan',
      'How it was registered', 'How registered', 'Corrected', 'Not a work day reason',
      'Travel', 'Time away', 'Transport', 'Trips', 'Kilometres',
      'Who and what', 'Employee code', 'Company', 'Group', 'Project',
    ]) {
      expect(find.descendant(of: panel, matching: find.text(name)), findsOneWidget, reason: name);
    }
    expect(tester.widget<JitanToggle>(_toggleOf('Employee')).onChanged, isNull, reason: 'it can\'t be switched off');
    expect(tester.widget<JitanToggle>(_toggleOf('Counted')).value, isTrue);
    expect(tester.widget<JitanToggle>(_toggleOf('Project')).value, isFalse, reason: 'the new columns start off');
  });

  testWidgets('a column switched on shows at once with the server’s numbers; one switched off leaves; this browser keeps it', (tester) async {
    final store = MemorySessionStore();
    await _pump(tester, store);
    expect(find.text('Roof repairs'), findsNothing);
    await _openCustomise(tester);

    for (final name in ['Actual times', 'Late or left early', 'Over or under plan', 'How registered', 'Corrected', 'Employee code', 'Company', 'Group', 'Project']) {
      await _switch(tester, name);
    }
    await _switch(tester, 'Worked');
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();

    for (final text in [
      '08:30 – 16:00', // counted
      '08:20 – 16:00', // actual
      'Late 20m · Left 30m early',
      '−30m',
      'QR',
      'By hand',
      'KDV',
      'Almeco, PCA',
      'Blue collar',
      'Roof repairs',
    ]) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    expect(find.text('Worked'), findsNothing, reason: 'switched off');
    expect(find.text('7h 30m'), findsNothing);
    expect(store.read('jitan.timeRecords.columns'), 'counted,actual,overUnder,lateOrEarly,status,method,corrected,code,company,group,project');

    await tester.pumpWidget(const SizedBox());
    await _pump(tester, store);
    expect(find.text('Roof repairs'), findsOneWidget, reason: 'still on in this browser');
  });

  testWidgets('Restore default brings back Counted, Worked and Status and forgets the choice', (tester) async {
    final store = MemorySessionStore()..write('jitan.timeRecords.columns', 'counted,project');
    await _pump(tester, store);
    expect(find.text('Roof repairs'), findsOneWidget);
    await _openCustomise(tester);

    await tester.tap(find.text('Restore default'));
    await tester.pumpAndSettle();

    expect(find.text('Roof repairs'), findsNothing);
    expect(store.read('jitan.timeRecords.columns'), isNull);
    expect(tester.widget<TextButton>(find.widgetWithText(TextButton, 'Restore default')).onPressed, isNull, reason: 'already the default');
  });

  testWidgets('a day exactly on plan says so', (tester) async {
    final store = MemorySessionStore()..write('jitan.timeRecords.columns', 'overUnder');
    final api = FakeTimeRecordsApi();
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      TranslationScope(
        translations: Translations.english(),
        child: MaterialApp(
          theme: JitanTheme.web(),
          home: Scaffold(body: TimeRecordsScreen(api: api, companiesApi: FakeCompaniesApi(), today: _today, store: store)),
        ),
      ),
    );
    api.succeed([_day.copyWith(workedMinutes: 480)]);
    await tester.pumpAndSettle();

    expect(find.text('On plan'), findsOneWidget);
  });

  testWidgets('with every column on, Employee stays and the others slide sideways together (product owner, 2026-12-18)', (tester) async {
    final store = MemorySessionStore()..write('jitan.timeRecords.columns', TimeRecordColumn.values.map((c) => c.name).join(','));
    await _pump(tester, store);

    final side = find.byType(JitanSideScrollBar);
    expect(side, findsOneWidget);
    expect(tester.widget<JitanSideScrollBar>(side).controller.scrolls, isTrue);
    final nameAt = tester.getTopLeft(find.text('Kevin De Vos')).dx;
    final projectAt = tester.getTopLeft(find.text('Roof repairs')).dx;
    final headingAt = tester.getTopLeft(find.text('Project')).dx;

    final pointer = TestPointer(1, PointerDeviceKind.trackpad);
    await tester.sendEventToBinding(pointer.hover(tester.getCenter(find.text('Kevin De Vos'))));
    await tester.sendEventToBinding(pointer.scroll(const Offset(300, 0)));
    await tester.pump();

    expect(tester.getTopLeft(find.text('Kevin De Vos')).dx, nameAt, reason: 'Employee stays in place');
    expect(tester.getTopLeft(find.text('Roof repairs')).dx, projectAt - 300);
    expect(tester.getTopLeft(find.text('Project')).dx, headingAt - 300, reason: 'the column names slide with the rows');
  });

  testWidgets('the default columns fit and nothing slides', (tester) async {
    await _pump(tester, MemorySessionStore());
    expect(tester.widget<JitanSideScrollBar>(find.byType(JitanSideScrollBar)).controller.scrolls, isFalse);
  });
}
