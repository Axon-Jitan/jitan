import 'package:admin_web/src/locations/address_search_field.dart';
import 'package:admin_web/src/locations/location_map.dart';
import 'package:admin_web/src/projects/projects_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jitan_api_client/jitan_api_client.dart';
import 'package:jitan_core/jitan_core.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../support/fake_locations.dart';
import '../support/fake_projects.dart';

void main() {
  final now = DateTime(2026, 11, 10, 15);
  late FakeProjectsApi api;
  late FakeLocationsApi locations;

  setUp(() {
    api = FakeProjectsApi()
      ..projects = [
        projectDetails(lastUsed: DateTime(2026, 11, 10, 9).toUtc()),
        projectDetails(id: 4, sapNumber: 'P-0990', name: 'Cleaning the workshop', workshopId: 1),
        projectDetails(id: 5, sapNumber: 'P-0871', name: 'Customer installation', active: false),
      ];
    locations = FakeLocationsApi()..locations.add(location(1, 'Almeco workshop'));
  });

  Future<void> pump(WidgetTester tester, {LocationMaps? maps}) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      TranslationScope(
        translations: Translations.english(),
        child: MaterialApp(
          theme: JitanTheme.web(),
          home: Scaffold(body: ProjectsScreen(api: api, locationsApi: locations, maps: maps, clock: () => now)),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('the list (1562:2): Project number and name, the place, and when last used; the counts on the tabs, only an inactive one tagged', (tester) async {
    await pump(tester);

    expect(find.text('P-1042 Office refurbishment'), findsOneWidget);
    expect(find.text('Client site · Mouscron'), findsWidgets);
    expect(find.text('Our workshop · Almeco workshop'), findsOneWidget);
    expect(find.text('Inactive'), findsNWidgets(2), reason: 'the tab and the tag after the inactive project');
    expect(find.text('Status'), findsNothing);
    expect(find.text('09:00'), findsOneWidget);
    expect(find.text('3 projects'), findsNothing, reason: 'the counts are on the tabs');
    expect(find.text('3'), findsOneWidget, reason: 'All 3');

    await tester.tap(find.text('Inactive').first);
    await tester.pumpAndSettle();
    expect(find.text('P-0871 Customer installation'), findsOneWidget);
    expect(find.text('P-1042 Office refurbishment'), findsNothing);
  });

  testWidgets('search narrows by Project number or name, and says when nothing matches', (tester) async {
    await pump(tester);

    await tester.enterText(find.byType(TextField), 'p-0990');
    await tester.pumpAndSettle();
    expect(find.text('P-0990 Cleaning the workshop'), findsOneWidget);
    expect(find.text('P-1042 Office refurbishment'), findsNothing);

    await tester.enterText(find.byType(TextField), 'nothing like this');
    await tester.pumpAndSettle();
    expect(find.text('No matching projects'), findsOneWidget);
    expect(find.text('Try another name or project number.'), findsOneWidget);
  });

  testWidgets('nothing yet', (tester) async {
    api.projects = [];
    await pump(tester);
    expect(find.text('No projects yet'), findsOneWidget);
    expect(find.text('Projects come from SAP and appear here automatically.'), findsOneWidget);
    expect(find.byType(JitanPrimaryButton), findsNothing, reason: 'nothing is added here');
  });

  testWidgets('a failure, with a retry', (tester) async {
    api.fail = const ApiClientException.network('down');
    await pump(tester);
    expect(find.text('Unable to load projects. Try again →'), findsOneWidget);
  });

  testWidgets('a client project opens to look at (1733:195): its number, name, address and area as plain lines, and only Close', (tester) async {
    await pump(tester, maps: fakeLocationMaps(geocoder: FakeGeocoder()));
    await tester.tap(find.text('P-1042 Office refurbishment'));
    await tester.pumpAndSettle();

    final panel = find.byType(JitanSidePanel);
    expect(find.descendant(of: panel, matching: find.text('P-1042 Office refurbishment')), findsOneWidget, reason: 'the title');
    expect(find.text('Active · Client site'), findsOneWidget);
    expect(find.descendant(of: panel, matching: find.text('P-1042')), findsOneWidget);
    expect(find.descendant(of: panel, matching: find.text('Office refurbishment')), findsOneWidget);
    expect(find.descendant(of: panel, matching: find.text('Address')), findsOneWidget);
    expect(find.descendant(of: panel, matching: find.text('Area')), findsOneWidget);
    expect(find.text('Projects come from SAP. Changes are made there.'), findsOneWidget);

    expect(find.descendant(of: panel, matching: find.byType(TextField)), findsNothing, reason: 'nothing to type');
    expect(find.byType(AddressSearchField), findsNothing);
    expect(find.byType(JitanPrimaryButton), findsNothing, reason: 'no Save');
    for (final gone in ['Add project', 'Save', 'Deactivate', 'Reactivate', 'Cancel']) {
      expect(find.text(gone), findsNothing, reason: gone);
    }

    await tester.tap(find.widgetWithText(JitanSecondaryButton, 'Close'));
    await tester.pumpAndSettle();
    expect(panel, findsNothing);
  });

  testWidgets('a project at our workshop names its workshop, on the map and in a line; no address of its own', (tester) async {
    await pump(tester);
    await tester.tap(find.text('P-0990 Cleaning the workshop'));
    await tester.pumpAndSettle();

    expect(find.text('Active · Our workshop'), findsOneWidget);
    expect(find.text('Almeco workshop · its own area'), findsOneWidget);
    expect(find.text('Workshop'), findsOneWidget);
    expect(find.text('Almeco workshop'), findsOneWidget);
    expect(find.text('Address'), findsNothing);
  });

  testWidgets('an inactive project says so under its name, and cannot be switched on here', (tester) async {
    await pump(tester);
    await tester.tap(find.text('P-0871 Customer installation'));
    await tester.pumpAndSettle();

    expect(find.text('Inactive · Client site'), findsOneWidget);
    expect(find.text('Reactivate'), findsNothing);
  });

  testWidgets('a project that can’t be read says so', (tester) async {
    await pump(tester);
    api.fail = const ApiClientException.network('down');
    await tester.tap(find.text('P-1042 Office refurbishment'));
    await tester.pumpAndSettle();

    expect(find.byType(JitanInlineError), findsOneWidget);
    expect(find.text('Close'), findsOneWidget);
  });
}
