import 'package:admin_web/src/time_records/time_record_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jitan_core/jitan_core.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

Finder _line(String text) => find.text(text, findRichText: true);

Future<void> _show(WidgetTester tester, TimeRecordDay day, {double width = 1440}) async {
  tester.view.physicalSize = Size(width, 1000);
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

    expect(_line('Client work  5h 00m'), findsOneWidget);
    expect(_line('Internal work  2h 05m'), findsOneWidget);
  });

  testWidgets('under an hour a time has no "0h" (Figma 1918:2)', (tester) async {
    await _show(tester, _day(breakdown: const ActivityBreakdown(clientMinutes: 34, internalMinutes: 32, otherMinutes: 81)));

    expect(_line('Client work  34m'), findsOneWidget);
    expect(_line('Other work  1h 21m'), findsOneWidget);
  });

  testWidgets('the split sits beside the total; on a phone, under it (Figma 1918:2)', (tester) async {
    final day = _day(status: TimeRecordStatus.working, soFar: 108, breakdown: const ActivityBreakdown(clientMinutes: 34, internalMinutes: 32, otherMinutes: 42));
    await _show(tester, day);
    final total = tester.getTopLeft(find.text('1h 48m'));
    final client = tester.getTopLeft(_line('Client work  34m'));
    expect(client.dx, greaterThan(total.dx + 100), reason: 'beside');
    expect(find.byType(VerticalDivider), findsOneWidget);

    await _show(tester, day, width: 390);
    final narrowTotal = tester.getTopLeft(find.text('1h 48m'));
    final narrowClient = tester.getTopLeft(_line('Client work  34m'));
    expect(narrowClient.dy, greaterThan(narrowTotal.dy), reason: 'under');
    expect(find.byType(VerticalDivider), findsNothing);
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

    expect(_line('[DEV] Alpha  3h 20m'), findsOneWidget);
    expect(_line('[DEV] Beta  1h 50m'), findsOneWidget);
    expect(find.textContaining('[DEV] Gamma', findRichText: true), findsNothing);
    expect(_line('Other projects  1h 40m'), findsOneWidget);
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

    expect(find.textContaining('[DEV] Alpha', findRichText: true), findsNothing);
  });

  testWidgets('a day still running is counted so far, and its finish says still working', (tester) async {
    await _show(tester, _day(status: TimeRecordStatus.working, soFar: 119));

    expect(find.text('Counted so far'), findsOneWidget);
    expect(find.text('Still working'), findsOneWidget);
  });
}
