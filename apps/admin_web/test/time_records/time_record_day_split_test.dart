import 'package:admin_web/src/time_records/time_record_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jitan_core/jitan_core.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

Future<void> _show(WidgetTester tester, TimeRecordDay day) async {
  tester.view.physicalSize = const Size(1440, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(TranslationScope(
    translations: Translations.english(),
    child: MaterialApp(
      theme: JitanTheme.web(),
      home: Scaffold(body: TimeRecordDialog(day: day, mayCorrect: false)),
    ),
  ));
}

TimeRecordDay _day({ActivityBreakdown? breakdown, TimeRecordStatus status = TimeRecordStatus.complete, int? soFar}) =>
    TimeRecordDay(
      employeeId: 1,
      employeeCode: 'EMU1',
      date: DateTime.utc(2026, 12, 21),
      status: status,
      workedSoFarMinutes: soFar,
      breakdown: breakdown,
    );

void main() {
  testWidgets('a day of two kinds of work shows one row per kind, with its time (Figma 1914:3)', (tester) async {
    await _show(
      tester,
      _day(breakdown: const ActivityBreakdown(clientMinutes: 300, internalMinutes: 125)),
    );

    expect(find.text('Client work'), findsOneWidget);
    expect(find.text('5h 00m'), findsOneWidget);
    expect(find.text('2h 05m'), findsOneWidget);
  });

  testWidgets('a day of one kind on four projects shows three rows, the rest under one name', (tester) async {
    await _show(
      tester,
      _day(
        breakdown: const ActivityBreakdown(
          clientMinutes: 400,
          projects: [
            ProjectMinutes(name: '[DEV] Alpha', minutes: 200),
            ProjectMinutes(name: '[DEV] Beta', minutes: 110),
            ProjectMinutes(name: '[DEV] Gamma', minutes: 60),
            ProjectMinutes(name: '[DEV] Delta', minutes: 40),
          ],
        ),
      ),
    );

    expect(find.text('[DEV] Alpha'), findsOneWidget);
    expect(find.text('[DEV] Beta'), findsOneWidget);
    expect(find.text('[DEV] Gamma'), findsNothing);
    expect(find.text('Other projects'), findsOneWidget);
    expect(find.text('1h 40m'), findsOneWidget);
  });

  testWidgets('a day of one project shows no split', (tester) async {
    await _show(
      tester,
      _day(
        breakdown: const ActivityBreakdown(
          clientMinutes: 300,
          projects: [ProjectMinutes(name: '[DEV] Alpha', minutes: 300)],
        ),
      ),
    );

    expect(find.text('[DEV] Alpha'), findsNothing);
  });

  testWidgets('a day still running is counted so far, and its finish says still working', (tester) async {
    await _show(tester, _day(status: TimeRecordStatus.working, soFar: 119));

    expect(find.text('Counted so far'), findsOneWidget);
    expect(find.text('Still working'), findsOneWidget);
  });
}
