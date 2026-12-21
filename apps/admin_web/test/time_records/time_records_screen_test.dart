import 'package:admin_web/src/period/period_button.dart';
import 'package:admin_web/src/period/chosen_period.dart';
import 'package:admin_web/src/time_records/time_records_controller.dart';
import 'package:admin_web/src/time_records/time_record_status_filter.dart';
import 'package:admin_web/src/time_records/time_records_screen.dart';
import 'dart:convert';

import 'package:excel/excel.dart' hide Border;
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

final _complete = recordDay(
  1,
  'Disan',
  'Ssebowa',
  'SBW',
  DateTime.utc(2026, 10, 21),
  TimeRecordStatus.complete,
  start: recordTime('07:58', rounded: '08:00'),
  finish: recordTime('16:31', rounded: '16:30', method: TimeRecordMethod.manual, byHand: true, reason: 'Forgot to tap'),
);
final _missing = recordDay(
  2,
  'Kevin',
  'De Vos',
  'KDV',
  DateTime.utc(2026, 10, 20),
  TimeRecordStatus.missingFinish,
  start: recordTime('08:03', rounded: '08:15'),
);
final _working = recordDay(
  3,
  'Fabian',
  'Peeters',
  'FPT',
  DateTime.utc(2026, 10, 22),
  TimeRecordStatus.working,
  start: recordTime('08:01', rounded: '08:15', method: TimeRecordMethod.geofence),
);

Future<(FakeTimeRecordsApi, FakeCompaniesApi)> _pump(
  WidgetTester tester, {
  TimeRecordStatusFilter? status,
  ({DateTime from, DateTime to})? range,
  String? search,
  void Function(String name, List<int> bytes, String type)? download,
}) async {
  tester.view.physicalSize = const Size(1440, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final api = FakeTimeRecordsApi();
  final companies = FakeCompaniesApi();
  await tester.pumpWidget(
    TranslationScope(
      translations: Translations.english(),
      child: MaterialApp(
        theme: JitanTheme.web(),
        home: Scaffold(
          body: TimeRecordsScreen(api: api, companiesApi: companies, today: _today, status: status, range: range, search: search, download: download ?? (_, _, _) {}),
        ),
      ),
    ),
  );
  companies.succeed([company(7, 'Almeco'), company(8, 'PCA')]);
  await tester.pump();
  return (api, companies);
}

void main() {
  group('periods (the Dashboard\'s picker, 2026-12-11)', () {
    test('"Last 7 days" at first; every shortcut fits what the server takes', () {
      final controller = TimeRecordsController(_FakeApiForPeriods(), today: _today);
      expect(controller.dates, (DateTime.utc(2026, 10, 16), DateTime.utc(2026, 10, 22)));
      for (final preset in PeriodPreset.values) {
        final period = ChosenPeriod.of(preset, _today());
        final days = DateTime.utc(period.to.year, period.to.month, period.to.day)
                .difference(DateTime.utc(period.from.year, period.from.month, period.from.day))
                .inDays +
            1;
        expect(days, lessThanOrEqualTo(TimeRecordList.maxPeriodDays), reason: preset.name);
      }
    });

    test('‹ and › step a period by its own length, a month by months, and never past today (Figma 1766:2)', () {
      final today = _today(); // Thursday 22 October 2026
      (DateTime, DateTime, PeriodPreset)? step(PeriodPreset preset, {required bool forward}) {
        final next = ChosenPeriod.of(preset, today).stepped(forward: forward, today: today);
        return next == null ? null : (next.from, next.to, next.preset);
      }

      expect(step(PeriodPreset.today, forward: false), (DateTime(2026, 10, 21), DateTime(2026, 10, 21), PeriodPreset.yesterday));
      expect(step(PeriodPreset.today, forward: true), isNull, reason: 'tomorrow has not come');
      expect(step(PeriodPreset.yesterday, forward: true), (DateTime(2026, 10, 22), DateTime(2026, 10, 22), PeriodPreset.today));
      expect(step(PeriodPreset.yesterday, forward: false), (DateTime(2026, 10, 20), DateTime(2026, 10, 20), PeriodPreset.custom));
      expect(step(PeriodPreset.last7Days, forward: false), (DateTime(2026, 10, 9), DateTime(2026, 10, 15), PeriodPreset.custom));
      expect(step(PeriodPreset.thisMonth, forward: false), (DateTime(2026, 9), DateTime(2026, 9, 30), PeriodPreset.lastMonth));
      expect(step(PeriodPreset.lastMonth, forward: true), (DateTime(2026, 10), DateTime(2026, 10, 22), PeriodPreset.thisMonth));
      expect(step(PeriodPreset.lastMonth, forward: false), (DateTime(2026, 8), DateTime(2026, 8, 31), PeriodPreset.custom));
      expect(step(PeriodPreset.thisYear, forward: false), (DateTime(2025), DateTime(2025, 12, 31), PeriodPreset.custom));
      final back = ChosenPeriod(PeriodPreset.custom, DateTime(2026, 10, 9), DateTime(2026, 10, 15));
      final forward = back.stepped(forward: true, today: today)!;
      expect((forward.from, forward.to, forward.preset), (DateTime(2026, 10, 16), DateTime(2026, 10, 22), PeriodPreset.last7Days));
    });
  });

  testWidgets('the column names head the first day only; a day folds from its date; ‹ › step the period (Figma 1766:2)', (tester) async {
    final (api, _) = await _pump(tester);
    api.succeed([_working, _complete, _missing]);
    await tester.pump();
    await tester.pump();

    expect(find.text('Employee'), findsOneWidget, reason: 'not repeated per day');
    expect(find.text('Disan Ssebowa'), findsOneWidget);
    await tester.tap(find.text('Yesterday'));
    await tester.pump();
    expect(find.text('Disan Ssebowa'), findsNothing, reason: 'Yesterday folded');
    expect(find.text('1 finished'), findsOneWidget, reason: 'its summary stays');
    await tester.tap(find.text('Today'));
    await tester.pump();
    expect(find.text('Employee'), findsOneWidget, reason: 'the first open day takes the column names');
    await tester.tap(find.text('Yesterday'));
    await tester.pump();
    expect(find.text('Disan Ssebowa'), findsOneWidget);

    await tester.tap(find.byTooltip('Previous period'));
    await tester.pump();
    expect(api.calls.last.$1, DateTime.utc(2026, 10, 9));
    expect(api.calls.last.$2, DateTime.utc(2026, 10, 15));
    await tester.tap(find.byTooltip('Next period'));
    await tester.pump();
    expect((api.calls.last.$1, api.calls.last.$2), (DateTime.utc(2026, 10, 16), DateTime.utc(2026, 10, 22)));
    final calls = api.calls.length;
    await tester.tap(find.byTooltip('Next period'));
    await tester.pump();
    expect(api.calls.length, calls, reason: 'nothing after today');
  });

  testWidgets('scrolled, the date of the day at the top and the column names stay there (Figma 1771:568)', (tester) async {
    final (api, _) = await _pump(tester);
    api.succeed([
      for (final (d, date) in [DateTime.utc(2026, 10, 22), DateTime.utc(2026, 10, 21), DateTime.utc(2026, 10, 20)].indexed)
        for (var i = 0; i < 5; i++)
          recordDay(d * 10 + i, 'Person$d$i', 'Test', 'P$d$i', date, TimeRecordStatus.working, start: recordTime('08:00')),
    ]);
    await tester.pump();
    await tester.pump();
    tester.view.physicalSize = const Size(1440, 700);
    await tester.pump();
    final top = tester.getTopLeft(find.byType(CustomScrollView)).dy;
    expect(find.text('Employee'), findsOneWidget, reason: 'once, at rest');

    // Past Today's rows: Today's date stays at the top with the names under it.
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -200));
    await tester.pump();
    expect(tester.getTopLeft(find.text('Today')).dy - top, inInclusiveRange(0, 30));
    expect(tester.getTopLeft(find.text('Employee')).dy - top, inInclusiveRange(30, 120));

    // Past Today's card: Yesterday's date takes its place, the names under it.
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -220));
    await tester.pump();
    expect(find.text('Today'), findsNothing);
    expect(find.text('Employee'), findsOneWidget, reason: 'still once');
    final names = tester.getTopLeft(find.text('Employee')).dy;
    expect(names - top, inInclusiveRange(0, 120), reason: 'at the top of the list');
    final yesterday = tester.getTopLeft(find.text('Yesterday')).dy;
    expect(yesterday, lessThan(names), reason: 'the date above the names');
    expect(yesterday - top, inInclusiveRange(0, 60));
  });

  testWidgets('loads the last 7 days for every company and shows the days grouped, newest first (Figma 1565:2)', (tester) async {
    final (api, _) = await _pump(tester);
    expect(api.calls.single, (DateTime.utc(2026, 10, 16), DateTime.utc(2026, 10, 22), null, ''));

    api.succeed([_working, _complete, _missing]);
    await tester.pump();
    await tester.pump();

    expect(find.textContaining('day to review'), findsNothing, reason: 'the count is on the To review tab');
    expect(_tabs(tester).counts, {TimeRecordStatusFilter.toReview: 1});
    for (final tab in ['All', 'To review', 'Finished', 'More']) {
      expect(find.text(tab), findsOneWidget, reason: tab);
    }
    for (final header in ['Employee', 'Counted', 'Worked', 'Status']) {
      expect(find.text(header), findsOneWidget, reason: header);
    }
    for (final heading in ['Today', 'Thursday 22 October', 'Yesterday', 'Wednesday 21 October', 'Tuesday', '20 October']) {
      expect(find.text(heading), findsOneWidget, reason: heading);
    }
    expect(find.text('1 working'), findsOneWidget);
    expect(find.text('1 finished'), findsOneWidget);
    expect(find.text('1 to review'), findsOneWidget);
    expect(find.text('08:00 – 16:30'), findsOneWidget);
    expect(find.text('07:58 – 16:31'), findsNothing, reason: 'the actual times are in the day\'s panel');
    expect(find.text('08:15 – …'), findsOneWidget, reason: 'still working');
    expect(find.text('08:15 – —'), findsOneWidget, reason: 'no finish');
    expect(find.text('Registered'), findsOneWidget);
    expect(find.text('Missing finish'), findsOneWidget);
    expect(find.text('Working'), findsOneWidget);
    expect(find.text('Automatic'), findsNothing, reason: 'the method is in the day\'s panel');
    expect(find.text('Fix'), findsOneWidget, reason: 'only the missing finish asks HR to act');
    expect(find.text('View'), findsNothing);
  });

  testWidgets('every day shows five people, the rest behind one line that opens; search shows them all; no rows of dashes (Figma 1743:2)', (tester) async {
    TimeRecordDay waiting(int id, String first, String start) => recordDay(id, first, 'Claes', 'C$id', DateTime.utc(2026, 10, 22), TimeRecordStatus.notStarted, plannedStart: start);
    final names = ['Hanne', 'Jonas', 'Emma', 'Tom', 'Koen', 'Femke', 'Wout'];
    final (api, _) = await _pump(tester);
    api.succeed([waiting(10, names[0], '08:30'), _working, for (final (i, name) in names.indexed.skip(1)) waiting(10 + i, name, '07:45')]);
    await tester.pump();
    await tester.pump();

    expect(find.text('1 working · 7 not started'), findsOneWidget, reason: 'the day heading');
    expect(find.textContaining('Claes'), findsNWidgets(4), reason: 'five people: who is working and four who have not started');
    expect(find.text('3 more not started'), findsOneWidget, reason: 'one line for the others');
    expect(find.text('Wout Claes'), findsNothing);
    expect(find.text('—'), findsNothing);
    expect(tester.getTopLeft(find.text('Fabian Peeters')).dy, lessThan(tester.getTopLeft(find.text('Hanne Claes')).dy), reason: 'who is working comes first');
    expect(find.text('Not started · from 08:30'), findsOneWidget);

    await tester.tap(find.text('Show'));
    await tester.pump();
    expect(find.textContaining('Claes'), findsNWidgets(7));
    expect(find.text('—'), findsNothing, reason: 'a row without times leaves the columns empty');

    await tester.tap(find.text('Hide'));
    await tester.pump();
    expect(find.text('Wout Claes'), findsNothing);

    await tester.enterText(find.byType(TextField).first, 'Claes');
    await tester.pump(const Duration(milliseconds: 600));
    api.succeed([for (final (i, name) in names.indexed) waiting(10 + i, name, '08:30')]);
    await tester.pump();
    await tester.pump();
    expect(find.textContaining(' Claes'), findsNWidgets(7), reason: 'a search never hides what it found (the search field holds the eighth "Claes")');
    expect(find.text('Show'), findsNothing);
  });

  testWidgets('a day with five people or fewer shows everyone, with no line for others', (tester) async {
    TimeRecordDay waiting(int id, String first) => recordDay(id, first, 'Claes', 'C$id', DateTime.utc(2026, 10, 22), TimeRecordStatus.notStarted, plannedStart: '08:30');
    final (api, _) = await _pump(tester);
    api.succeed([_working, for (final (i, name) in ['Hanne', 'Jonas', 'Emma', 'Tom'].indexed) waiting(10 + i, name)]);
    await tester.pump();
    await tester.pump();

    expect(find.textContaining('Claes'), findsNWidgets(4));
    expect(find.text('Show'), findsNothing);
    expect(find.textContaining('more'), findsNothing);
  });

  testWidgets('Worked: what a finished day counts as; only a status HR must act on has a dot (Figma 1722:2)', (tester) async {
    final (api, _) = await _pump(tester);
    api.succeed([_working, _complete.copyWith(workedMinutes: 8 * 60), _missing]);
    await tester.pump();
    await tester.pump();

    expect(find.text('8h'), findsOneWidget, reason: 'only the finished day has a worked time');
    JitanStatusLabel label(String text) => tester.widget(find.widgetWithText(JitanStatusLabel, text));
    expect(label('Missing finish').dot, isTrue);
    expect(label('Missing finish').color, JitanColors.warning);
    for (final quiet in ['Registered', 'Working']) {
      expect(label(quiet).dot, isFalse, reason: quiet);
      expect(label(quiet).color, JitanColors.inkMuted, reason: quiet);
    }
  });

  testWidgets('a late day comes before those who finished on time, and the line says what the others are (Figma 1743:2)', (tester) async {
    List<TimeRecordDay> onTime(int n, int day) => [
      for (var i = 0; i < n; i++)
        recordDay(30 + i, 'Lars$i', 'Maes', 'L$i', DateTime.utc(2026, 10, day), TimeRecordStatus.complete, start: _complete.start, finish: _complete.finish)
            .copyWith(attendance: DayAttendance.onTime),
    ];
    final late = recordDay(50, 'Nora', 'Pauwels', 'NPA', DateTime.utc(2026, 10, 21), TimeRecordStatus.complete, start: _complete.start, finish: _complete.finish)
        .copyWith(attendance: DayAttendance.late);
    final (api, _) = await _pump(tester);
    api.succeed([...onTime(7, 21), late, ...onTime(4, 20)]);
    await tester.pump();
    await tester.pump();

    expect(find.text('3 more finished on time'), findsOneWidget, reason: 'Wednesday: Nora and four on time, three behind the line');
    expect(find.textContaining('Lars'), findsNWidgets(8), reason: 'four on Wednesday, and all four of Tuesday');
    expect(tester.getTopLeft(find.text('Nora Pauwels')).dy, lessThan(tester.getTopLeft(find.text('Lars0 Maes').first).dy), reason: 'a late day is what HR should see first');
    expect(find.text('Show'), findsOneWidget, reason: 'Tuesday has four people: no line');

    await tester.tap(find.text('Show'));
    await tester.pump();
    expect(find.textContaining('Lars'), findsNWidgets(11));
    expect(find.text('Hide'), findsOneWidget);
  });

  testWidgets('a day many have no registration on: five shown with their Fix, the others behind the line', (tester) async {
    List<TimeRecordDay> none(int n, int day) => [
      for (var i = 0; i < n; i++) recordDay(20 + i, 'Emma$i', 'Smet', 'E$i', DateTime.utc(2026, 10, day), TimeRecordStatus.noRegistration),
    ];
    final (api, _) = await _pump(tester);
    api.succeed([_complete, ...none(7, 21), _missing, ...none(4, 20)]);
    await tester.pump();
    await tester.pump();

    expect(find.text('3 more with no registration'), findsOneWidget);
    expect(find.text('7 to review · 1 finished'), findsOneWidget, reason: 'they all count in the heading');
    expect(find.text('Fix'), findsNWidgets(9), reason: 'four on Wednesday; Tuesday: the missing finish and four rows');
    expect(tester.getTopLeft(find.text('Disan Ssebowa')).dy, lessThan(tester.getTopLeft(find.text('Emma0 Smet').first).dy));

    await tester.tap(find.text('Show'));
    await tester.pump();
    expect(find.text('Fix'), findsNWidgets(12));
    expect(find.text('Hide'), findsOneWidget);
  });

  testWidgets('when the others are not all alike, the line only counts them', (tester) async {
    final late = [
      for (var i = 0; i < 7; i++)
        recordDay(60 + i, 'Nora$i', 'Pauwels', 'N$i', DateTime.utc(2026, 10, 21), TimeRecordStatus.complete, start: _complete.start, finish: _complete.finish)
            .copyWith(attendance: DayAttendance.late),
    ];
    final (api, _) = await _pump(tester);
    api.succeed(late);
    await tester.pump();
    await tester.pump();

    expect(find.textContaining('Nora'), findsNWidgets(5));
    expect(find.text('2 more'), findsOneWidget);
  });

  testWidgets('Export: the days on the page as a file, one row per employee per day (CSV and Excel)', (tester) async {
    final files = <(String, List<int>, String)>[];
    final (api, _) = await _pump(tester, download: (name, bytes, type) => files.add((name, bytes, type)));
    expect(tester.widget<JitanPrimaryButton>(find.widgetWithText(JitanPrimaryButton, 'Export')).onPressed, isNull, reason: 'nothing to export yet');
    api.succeed([_working, _complete, _missing]);
    await tester.pump();
    await tester.pump();

    await tester.tap(find.text('Export'));
    await tester.pump();
    await tester.tap(find.text('CSV (.csv)'));
    await tester.pump();
    final (name, bytes, type) = files.single;
    expect(name, 'jitan-time-records-2026-10-16_2026-10-22.csv');
    expect(type, 'text/csv');
    expect(utf8.decode(bytes.sublist(3)).trim().split('\r\n'), [
      'Date;Employee code;First name;Last name;Counted start;Counted finish;Actual start;Actual finish;Method;Status;Reason',
      '2026-10-22;FPT;Fabian;Peeters;08:15;;08:01;;Automatic;Working;',
      '2026-10-21;SBW;Disan;Ssebowa;08:00;16:30;07:58;16:31;QR;Registered;Forgot to tap',
      '2026-10-20;KDV;Kevin;De Vos;08:15;;08:03;;QR;Missing finish;',
    ]);

    await tester.tap(find.text('To review'));
    await tester.pump();
    await tester.tap(find.text('Export'));
    await tester.pump();
    await tester.tap(find.text('Excel (.xlsx)'));
    await tester.pump();
    expect(files.last.$1, 'jitan-time-records-2026-10-16_2026-10-22.xlsx');
    final sheet = Excel.decodeBytes(files.last.$2).tables.values.first;
    expect(sheet.maxRows, 2, reason: 'the titles and the one day to review');
  });

  testWidgets('the tabs and More narrow the loaded days; company and period reload', (tester) async {
    final (api, _) = await _pump(tester);
    api.succeed([_working, _complete, _missing]);
    await tester.pump();
    await tester.pump();

    await tester.tap(find.text('More'));
    await tester.pumpAndSettle();
    for (final choice in ['On time', 'Late', 'Left early', 'Corrected', 'Pending review', 'Not started']) {
      expect(find.text(choice), findsOneWidget, reason: choice);
    }
    await tester.ensureVisible(find.widgetWithText(JitanMenuItem, 'Missing finish'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(JitanMenuItem, 'Missing finish'));
    await tester.pumpAndSettle();
    expect(find.text('More'), findsNothing, reason: 'the tab says what was chosen');
    expect(find.text('Kevin De Vos'), findsOneWidget);
    expect(find.text('Disan Ssebowa'), findsNothing);
    expect(api.calls, hasLength(1), reason: 'the status needs no reload');

    await tester.tap(find.text('Finished'));
    await tester.pump();
    expect(find.text('More'), findsOneWidget);
    expect(find.text('Disan Ssebowa'), findsOneWidget);
    expect(find.text('Kevin De Vos'), findsNothing);

    await tester.tap(find.text('To review'));
    await tester.pump();
    expect(find.text('Kevin De Vos'), findsOneWidget);

    tester.widget<JitanFilterSelect<int?>>(find.byType(JitanFilterSelect<int?>)).onChanged(7);
    await tester.pump();
    expect(api.calls.last.$3, 7);
    api.succeed([]);
    await tester.pump();
    await tester.pump();

    _choose(tester, PeriodPreset.lastMonth);
    await tester.pump();
    expect((api.calls.last.$1, api.calls.last.$2), (DateTime.utc(2026, 9, 1), DateTime.utc(2026, 9, 30)));
    api.succeed([]);
    await tester.pump();
    await tester.pump();
    expect(find.text('No matching records'), findsOneWidget, reason: 'filters are set');
    expect(find.text('Clear'), findsNothing, reason: 'All, the × in the search and All companies undo each filter');
  });

  testWidgets('opened for one employee (from the Dashboard): the search is filled in and sent, and nothing pops up', (tester) async {
    final (api, _) = await _pump(tester, search: 'SBW');
    api.succeed([_complete]);
    await tester.pumpAndSettle();

    expect(api.calls.last.$4, 'SBW');
    expect(find.widgetWithText(TextField, 'SBW'), findsOneWidget);
    expect(find.text('Disan Ssebowa'), findsOneWidget, reason: 'the row only: no day pop-up');
  });

  testWidgets('a row opens its day: actual and rounded start and finish, and why a time was entered afterwards (Figma 1566:2)', (tester) async {
    final (api, _) = await _pump(tester);
    // Without a company to correct in, a missing finish can only be looked at.
    final missingNoCompany = recordDay(2, 'Kevin', 'De Vos', 'KDV', DateTime.utc(2026, 10, 20), TimeRecordStatus.missingFinish,
        start: recordTime('08:03', rounded: '08:15'), companyIds: const []);
    api.succeed([_complete, missingNoCompany]);
    await tester.pump();
    await tester.pump();
    expect(find.text('Fix'), findsNothing, reason: 'no company to correct it in');

    await tester.tap(find.text('Disan Ssebowa'));
    await tester.pumpAndSettle();

    expect(find.text('Disan Ssebowa'), findsNWidgets(2), reason: 'the row and the title');
    expect(find.text('Wednesday 21 October · Registered'), findsOneWidget);
    expect(find.text('Start'), findsOneWidget);
    expect(find.text('07:58'), findsOneWidget);
    expect(find.text('16:30'), findsOneWidget);
    expect(find.text('In the app\nEntered afterwards: Forgot to tap'), findsOneWidget);
    expect(find.text('Rounded with the schedule’s rules. What was registered is always kept.'), findsOneWidget);

    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kevin De Vos'));
    await tester.pumpAndSettle();
    expect(find.text('Not registered'), findsOneWidget, reason: 'missing finish');
    expect(find.text('Correct time'), findsNothing, reason: 'no company to correct it in');
  });

  testWidgets('empty period, and a failure with retry', (tester) async {
    final (api, _) = await _pump(tester);
    api.succeed([]);
    await tester.pump();
    await tester.pump();
    expect(find.text('No time records'), findsOneWidget);

    _choose(tester, PeriodPreset.yesterday);
    await tester.pump();
    expect(find.text('Loading time records…'), findsOneWidget);
    api.fail(const ApiClientException.network('offline'));
    await tester.pump();
    await tester.pump();
    await tester.tap(find.text('Unable to load time records. Try again →'));
    await tester.pump();
    expect(api.calls, hasLength(3));
  });

  testWidgets('opened from the Dashboard: exact days and "To review", until a period is chosen', (tester) async {
    final (api, _) = await _pump(
      tester,
      status: TimeRecordStatusFilter.toReview,
      range: (from: DateTime.utc(2026, 10, 1), to: DateTime.utc(2026, 10, 23)),
    );
    api.succeed([_working, _complete, _missing]);
    await tester.pump();
    await tester.pump();

    expect((api.calls.single.$1, api.calls.single.$2), (DateTime.utc(2026, 10, 1), DateTime.utc(2026, 10, 23)));
    expect(find.text('1 – 23 Oct 2026'), findsOneWidget, reason: 'the period button');
    expect(_tabs(tester).value, TimeRecordStatusFilter.toReview);
    expect(find.text('Kevin De Vos'), findsOneWidget, reason: 'the missing finish');
    expect(find.text('Disan Ssebowa'), findsNothing);

    _choose(tester, PeriodPreset.last7Days);
    await tester.pump();
    expect((api.calls.last.$1, api.calls.last.$2), (DateTime.utc(2026, 10, 16), DateTime.utc(2026, 10, 22)));
  });

  test('a link names the status, and only a known one', () {
    expect(TimeRecordStatusFilter.fromWire('to_review'), TimeRecordStatusFilter.toReview);
    expect(
      TimeRecordStatusFilter.fromWire(TimeRecordStatus.pendingReview.wireName),
      const TimeRecordStatusFilter.only(TimeRecordStatus.pendingReview),
    );
    expect(TimeRecordStatusFilter.fromWire('finished'), TimeRecordStatusFilter.finished);
    expect(TimeRecordStatusFilter.fromWire('left_early'), const TimeRecordStatusFilter.attended(DayAttendance.leftEarly));
    expect(TimeRecordStatusFilter.fromWire('not_started'), const TimeRecordStatusFilter.only(TimeRecordStatus.notStarted));
    expect(TimeRecordStatusFilter.fromWire('anything'), isNull);
  });

  test('the attendance filter lets through only those days', () {
    TimeRecordDay day(DayAttendance? attendance) => TimeRecordDay(
      employeeId: 1,
      employeeCode: 'KDV',
      date: DateTime.utc(2026, 10, 21),
      status: TimeRecordStatus.complete,
      attendance: attendance,
    );
    const late = TimeRecordStatusFilter.attended(DayAttendance.late);
    expect([late.lets(day(DayAttendance.late)), late.lets(day(DayAttendance.onTime)), late.lets(day(null))], [true, false, false]);
  });

  testWidgets('a late or left-early day carries a mark after its status; a day on time none (Figma 1521:2)', (tester) async {
    final (api, _) = await _pump(tester);
    api.succeed([
      _complete.copyWith(attendance: DayAttendance.late),
      _working,
    ]);
    await tester.pump();
    await tester.pump();

    expect(find.text('Late'), findsOneWidget);
    expect(find.text('Left early'), findsNothing);

    _choose(tester, PeriodPreset.yesterday);
    await tester.pump();
    api.succeed([_complete.copyWith(attendance: DayAttendance.onTime)]);
    await tester.pump();
    await tester.pump();
    expect(find.text('On time'), findsNothing, reason: 'on time needs no mark');
  });
}

/// Picks [preset] in the period button, as the picker would.
JitanTextTabs<TimeRecordStatusFilter?> _tabs(WidgetTester tester) =>
    tester.widget(find.byType(JitanTextTabs<TimeRecordStatusFilter?>));

void _choose(WidgetTester tester, PeriodPreset preset) =>
    tester.widget<PeriodButton>(find.byType(PeriodButton)).onChanged(ChosenPeriod.of(preset, _today()));

class _FakeApiForPeriods implements TimeRecordsApi {
  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}
