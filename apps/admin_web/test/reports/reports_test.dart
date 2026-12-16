import 'dart:convert';

import 'package:admin_web/src/period/period_button.dart';
import 'package:admin_web/src/reports/report_export.dart';
import 'package:admin_web/src/reports/reports_screen.dart';
import 'package:excel/excel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jitan_api_client/jitan_api_client.dart';
import 'package:jitan_core/jitan_core.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../support/fake_companies_api.dart';
import '../support/fake_reports.dart';

const _titles = ['Code', 'First name', 'Last name', 'Planned', 'Worked', 'Difference', 'Travel', 'Days to review'];

void main() {
  late FakeReportsApi api;
  late MemorySessionStore store;
  late List<(String, List<int>, String)> downloads;
  late List<String> navigated;

  setUp(() {
    downloads = [];
    navigated = [];
    store = MemorySessionStore();
    api = FakeReportsApi()
      ..employees = [
        reportEmployee(1, 'Kevin', 'De Vos', 'KDV', registered: 9960),
        reportEmployee(
          2,
          'Fabian',
          'Peeters',
          'FPT',
          registered: 8460,
          toReview: 3,
          days: [
            HoursReportDay(date: DateTime.utc(2026, 10, 21), status: TimeRecordStatus.missingFinish, start: '08:00'),
            HoursReportDay(
              date: DateTime.utc(2026, 10, 19),
              status: TimeRecordStatus.complete,
              start: '08:00',
              finish: '16:30',
              registeredMinutes: 360,
              awayMinutes: 120,
            ),
          ],
        ),
      ];
  });

  Future<void> pump(WidgetTester tester, ) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(TranslationScope(
      translations: Translations.english(),
      child: MaterialApp(
        theme: JitanTheme.web(),
        home: Scaffold(
          body: ReportsScreen(
            api: api,
            companiesApi: FakeCompaniesApi(),
            store: store,
            today: () => DateTime(2026, 10, 23),
            download: (name, bytes, type) => downloads.add((name, bytes, type)),
            navigate: navigated.add,
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
  }

  /// The period picker's "Last month" (Figma `1475:16`): September 2026.
  Future<void> pickLastMonth(WidgetTester tester) async {
    await tester.tap(find.byType(PeriodButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Last month'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Apply'));
    await tester.pumpAndSettle();
  }

  testWidgets('kilometres, never travel hours: honest numbers, and no column when nobody travelled (Figma 1727:2, 1727:604)', (tester) async {
    await pump(tester);
    expect(find.text('Kilometres'), findsNothing, reason: 'nobody in the list travelled');
    expect(find.text('Travel'), findsNothing);
    expect(find.text('—'), findsNothing, reason: 'a cell with nothing to say stays empty');
    expect(find.text('Difference'), findsOneWidget, reason: 'the column; not a total');

    api.employees = [
      reportEmployee(1, 'Kevin', 'De Vos', 'KDV', trips: 40, metres: 1267600, unknownTrips: 1, travel: 600),
      reportEmployee(2, 'Fabian', 'Peeters', 'FPT', trips: 3, unknownTrips: 3, travel: 90),
      reportEmployee(3, 'Hanne', 'Claes', 'HCL', trips: 2, metres: 76000),
    ];
    await pickLastMonth(tester);

    expect(find.text('Kilometres'), findsNWidgets(2), reason: 'the total and the column');
    expect(find.text('Travel'), findsNothing, reason: 'travel shows as kilometres only');
    expect(find.text('76 km'), findsOneWidget);
    expect(find.text('1 268 km + 1 trip'), findsOneWidget, reason: 'one of Kevin\'s trips has no distance');
    expect(find.text('Unknown'), findsOneWidget, reason: 'trips, and a distance for none of them');
    expect(find.text('1 344 km + 4 trips'), findsOneWidget, reason: 'the total');
    expect(find.textContaining('counts trips without a distance: open the employee'), findsOneWidget);
  });

  testWidgets('an employee who travelled: Days and Trips; a trip says its kilometres or why it has none, and a place without a location opens Locations (Figma 1727:234)', (tester) async {
    final day = DateTime.utc(2026, 10, 20);
    api.employees = [
      reportEmployee(
        1,
        'Bram',
        'Goossens',
        'BGO',
        trips: 4,
        metres: 38000,
        unknownTrips: 3,
        days: [HoursReportDay(date: day, status: TimeRecordStatus.complete, start: '07:30', finish: '16:00', registeredMinutes: 480)],
        tripList: [
          ReportTrip(date: day, fromName: 'Workshop', toName: 'Mouscron site', missing: TripDistanceMissing.noLocation, placeName: 'Mouscron site'),
          ReportTrip(date: day, fromName: 'Workshop', toName: 'Engis', metres: 38000),
          ReportTrip(date: day, fromName: 'Engis', missing: TripDistanceMissing.unknownPlace),
          ReportTrip(date: day, fromName: 'Engis', toName: 'Island', missing: TripDistanceMissing.noRoute),
        ],
      ),
    ];
    await pump(tester);
    await tester.tap(find.textContaining('Bram Goossens'));
    await tester.pumpAndSettle();

    expect(find.text('38 km + 3 trips'), findsNWidgets(3), reason: 'the total, the row and the panel');
    expect(find.text('07:30 – 16:00'), findsOneWidget, reason: 'Days comes first');
    await tester.tap(find.text('Trips'));
    await tester.pumpAndSettle();

    expect(find.text('07:30 – 16:00'), findsNothing);
    expect(find.text('Workshop → Engis'), findsOneWidget);
    expect(find.text('38 km'), findsOneWidget);
    expect(find.text('Engis → Unknown place'), findsOneWidget);
    expect(find.text('Place not known'), findsOneWidget);
    expect(find.text('Route not found'), findsOneWidget);
    expect(navigated, isEmpty);

    await tester.tap(find.text('Mouscron site has no location'));
    await tester.pumpAndSettle();
    expect(navigated, ['/locations']);
    expect(find.text('Trips'), findsNothing, reason: 'the panel closed');
  });

  testWidgets('an employee without trips has no tabs', (tester) async {
    await pump(tester);
    await tester.tap(find.textContaining('Fabian Peeters'));
    await tester.pumpAndSettle();
    expect(find.text('Trips'), findsNothing);
    expect(find.text('Missing finish'), findsOneWidget);
  });

  testWidgets('someone who never registered anything: grey, "No registrations yet", and not in the totals', (tester) async {
    api.employees = [
      reportEmployee(1, 'Kevin', 'De Vos', 'KDV', planned: 6000, registered: 5400),
      HoursReportEmployee(employeeId: 3, firstName: 'Jonas', lastName: 'Claes', code: 'JCL', plannedMinutes: 4320, registeredMinutes: 0, daysToReview: 0, days: const [], everRegistered: false),
    ];
    await pump(tester);

    expect(find.text('No registrations yet'), findsOneWidget);
    expect(find.text('72h'), findsOneWidget, reason: 'their planned hours stay in their row');
    expect(find.text('100h'), findsNWidgets(2), reason: 'Kevin\'s planned hours, and the total without Jonas');
    expect(find.text('−72h'), findsNothing, reason: 'no shortfall for someone who does not use Jitan yet');
    expect(find.textContaining('1 without registrations yet is not in the totals'), findsOneWidget);
  });

  testWidgets('the period: this month up to today at first, totals, one row per employee, and what to review', (tester) async {
    await pump(tester);

    expect(api.calls.single, (DateTime(2026, 10), DateTime(2026, 10, 23), null));
    expect(find.byType(PeriodButton), findsOneWidget);
    expect(find.text('This month'), findsOneWidget);
    expect(find.text('1 – 23 Oct 2026'), findsOneWidget);
    expect(find.text('320h'), findsOneWidget, reason: 'planned');
    expect(find.text('+6h'), findsOneWidget);
    expect(find.text('−19h'), findsOneWidget);
    expect(find.text('3 days'), findsOneWidget);
    expect(find.textContaining('2 employees ·'), findsOneWidget);
  });

  testWidgets('a row opens the employee\'s days, with the time away', (tester) async {
    await pump(tester);

    await tester.tap(find.textContaining('Fabian Peeters'));
    await tester.pumpAndSettle();

    expect(find.text('1 – 23 Oct 2026 · FPT'), findsOneWidget);
    expect(find.text('Wed 21 October'), findsOneWidget);
    expect(find.text('Missing finish'), findsOneWidget);
    expect(find.text('Time away 2h'), findsOneWidget);
    expect(find.text('6h'), findsOneWidget);
  });

  testWidgets('search filters the rows and the totals', (tester) async {
    await pump(tester);

    await tester.enterText(find.byType(TextField), 'kdv');
    await tester.pumpAndSettle();

    expect(find.textContaining('Fabian'), findsNothing);
    expect(find.text('160h'), findsWidgets);

    await tester.enterText(find.byType(TextField), 'nobody');
    await tester.pumpAndSettle();
    expect(find.text('No matching employees'), findsOneWidget);
    expect(find.text('Try another name or code.'), findsOneWidget);
  });

  testWidgets('another period loads from the server and is remembered; an empty one says so and offers no export', (tester) async {
    api.emptyMonths = {'2026-09'};
    await pump(tester);

    await pickLastMonth(tester);

    expect(api.calls.last, (DateTime(2026, 9), DateTime(2026, 9, 30), null));
    expect(store.read('jitan.reports.period'), 'lastMonth');
    expect(find.text('Nothing registered in this period'), findsOneWidget);
    expect(tester.widget<JitanPrimaryButton>(find.byType(JitanPrimaryButton)).onPressed, isNull);
  });

  testWidgets('the days to review open in Time records, for the same period', (tester) async {
    await pump(tester);

    await tester.tap(find.byIcon(Icons.chevron_right_rounded));
    await tester.pump();
    expect(navigated, ['/time-records?status=to_review&from=2026-10-01&to=2026-10-23']);
  });

  testWidgets('a failed load says so and retries', (tester) async {
    api.fail = const ApiClientException.server(500, ApiError(code: 'internal_error', message: 'x'));
    await pump(tester);
    expect(find.text('Unable to load the report. Try again →'), findsOneWidget);

    api.fail = null;
    await tester.tap(find.text('Unable to load the report. Try again →'));
    await tester.pumpAndSettle();
    expect(find.textContaining('2 employees ·'), findsOneWidget);
  });

  testWidgets('export: Excel and CSV of what is on screen, named by period', (tester) async {
    await pump(tester);

    await tester.tap(find.widgetWithText(JitanPrimaryButton, 'Export'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Excel (.xlsx)'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(JitanPrimaryButton, 'Export'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('CSV (.csv)'));
    await tester.pumpAndSettle();

    expect(downloads.map((d) => d.$1), ['jitan-hours-2026-10-01_2026-10-23.xlsx', 'jitan-hours-2026-10-01_2026-10-23.csv']);
  });

  group('the file', () {
    final emma = reportEmployee(
      1,
      'Émma',
      'Janssens',
      'EJA',
      planned: 9600,
      registered: 9450,
      toReview: 1,
      trips: 4,
      metres: 96450,
      unknownTrips: 1,
      travel: 75,
    );

    test('Excel: titles, then hours as numbers', () {
      final book = Excel.decodeBytes(ReportExport.excel(_titles, [emma]));
      final rows = book.tables[book.getDefaultSheet()!]!.rows;

      expect(rows[0].first?.value.toString(), 'Code');
      expect(rows[1].map((c) => c?.value.toString()), ['EJA', 'Émma', 'Janssens', '160', '157.5', '-2.5', '1.25', '1', '4', '96.5', '1']);
    });

    test('CSV: semicolons, and é survives', () {
      final bytes = ReportExport.csv(_titles, [emma]);

      expect(bytes.take(3), [0xEF, 0xBB, 0xBF]);
      expect(utf8.decode(bytes.skip(3).toList()).split('\r\n')[1], 'EJA;Émma;Janssens;160.0;157.5;-2.5;1.25;1;4;96.5;1');
    });

    test('CSV: a name can not become a formula or a new column', () {
      final hostile = reportEmployee(2, '=HYPERLINK("x")', 'De;Vos', '+KDV');

      final line = utf8.decode(ReportExport.csv(_titles, [hostile]).skip(3).toList()).split('\r\n')[1];

      expect(line, startsWith("'+KDV;\"'=HYPERLINK(\"\"x\"\")\";\"De;Vos\";"));
    });
  });
}
