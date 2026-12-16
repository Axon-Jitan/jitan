import 'package:admin_web/src/locations/address_geocoder.dart';
import 'package:admin_web/src/locations/address_search_field.dart';
import 'package:admin_web/src/locations/location_map.dart';
import 'package:admin_web/src/projects/projects_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jitan_api_client/jitan_api_client.dart';
import 'package:jitan_core/jitan_core.dart';
import 'package:jitan_models/jitan_models.dart';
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
    expect(find.text('Projects appear here once they are in Jitan. They are not added on this page.'), findsOneWidget);
    expect(find.byType(JitanPrimaryButton), findsNothing, reason: 'nothing is added here');
  });

  testWidgets('a failure, with a retry', (tester) async {
    api.fail = const ApiClientException.network('down');
    await pump(tester);
    expect(find.text('Unable to load projects. Try again →'), findsOneWidget);
  });

  testWidgets('nothing is added here: no Add project, on the page or in a project (1731:2)', (tester) async {
    await pump(tester);
    expect(find.text('Add project'), findsNothing);

    await tester.tap(find.text('P-1042 Office refurbishment'));
    await tester.pumpAndSettle();
    expect(find.text('Add project'), findsNothing);
    expect(find.byType(JitanSegmentedSwitch<bool>), findsNothing, reason: 'the kind is not chosen here');
  });

  testWidgets('a project is changed and saved: its number and name', (tester) async {
    await pump(tester);
    await tester.tap(find.text('P-0990 Cleaning the workshop'));
    await tester.pumpAndSettle();

    await tester.enterText(find.widgetWithText(TextField, 'Cleaning the workshop'), 'Painting');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(JitanPrimaryButton, 'Save'));
    await tester.pumpAndSettle();

    expect(api.calls, ['update 4']);
    expect((api.saved.single.sapNumber, api.saved.single.name, api.saved.single.workshopId), ('P-0990', 'Painting', 1));
  });

  testWidgets('a row opens its project by name (1562:101); it keeps its kind; Save waits for a change; Deactivate asks first', (tester) async {
    await pump(tester);

    await tester.tap(find.text('P-0990 Cleaning the workshop'));
    await tester.pumpAndSettle();
    expect(find.text('P-0990 Cleaning the workshop'), findsWidgets, reason: 'the title');
    expect(find.text('Active · Our workshop'), findsOneWidget);
    expect(find.text('Almeco workshop · its own area'), findsOneWidget, reason: 'the workshop on the map');
    expect(tester.widget<JitanPrimaryButton>(find.widgetWithText(JitanPrimaryButton, 'Save')).onPressed, isNull, reason: 'nothing changed');
    expect(find.text('Client site'), findsNothing, reason: 'the kind is fixed once added: no switch');
    expect(find.text('Workshop'), findsOneWidget);

    await tester.tap(find.text('Deactivate'));
    await tester.pumpAndSettle();
    expect(find.text('Deactivate P-0990 Cleaning the workshop?'), findsOneWidget, reason: '1562:605');
    expect(api.calls, isEmpty, reason: 'nothing before HR agrees');
    await tester.tap(find.widgetWithText(JitanPrimaryButton, 'Deactivate'));
    await tester.pumpAndSettle();
    expect(api.calls, ['deactivate 4']);
    expect(find.text('P-0990 Cleaning the workshop deactivated.'), findsOneWidget);
  });

  testWidgets('an inactive project (1562:789) offers Reactivate, without asking', (tester) async {
    await pump(tester);
    await tester.tap(find.text('P-0871 Customer installation'));
    await tester.pumpAndSettle();
    expect(find.text('Inactive · Client site'), findsOneWidget);
    expect(find.text('This project is inactive'), findsOneWidget);
    expect(find.text('Deactivate'), findsNothing);
    await tester.tap(find.text('Reactivate'));
    await tester.pumpAndSettle();
    expect(api.calls, ['reactivate 5']);
    expect(find.text('P-0871 Customer installation reactivated.'), findsOneWidget);
  });

  testWidgets('a project at a client site: Search an address fills the address (1706:2)', (tester) async {
    final geocoder = FakeGeocoder()
      ..suggestions = [
        const AddressSuggestion(
          title: 'Industriepark 12',
          detail: '8790 Waregem, West Flanders, Belgium',
          street: 'Industriepark',
          number: '12',
          zipcode: '8790',
          city: 'Waregem',
          point: GeoPoint(latitude: 50.88, longitude: 3.42),
        ),
      ];
    await pump(tester, maps: fakeLocationMaps(geocoder: geocoder));
    await tester.tap(find.text('P-1042 Office refurbishment'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.descendant(of: find.byType(AddressSearchField), matching: find.byType(TextField)),
      'Indus',
    );
    await tester.pumpAndSettle(const Duration(milliseconds: 400));
    await tester.tap(find.text('Industriepark 12'));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(TextField, 'Industriepark'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'Waregem'), findsOneWidget);
  });

  testWidgets('a project at our workshop has no address of its own', (tester) async {
    await pump(tester, maps: fakeLocationMaps(geocoder: FakeGeocoder()));
    await tester.tap(find.text('P-0990 Cleaning the workshop'));
    await tester.pumpAndSettle();
    expect(find.byType(AddressSearchField), findsNothing);
  });
}
