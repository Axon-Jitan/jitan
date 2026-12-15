import 'package:admin_web/src/app/admin_app.dart';
import 'package:admin_web/src/locations/address_geocoder.dart';
import 'package:admin_web/src/locations/address_search_field.dart';
import 'package:admin_web/src/locations/locations_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jitan_api_client/jitan_api_client.dart';
import 'package:jitan_core/jitan_core.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../support/fake_locations.dart';
import '../support/test_services.dart';

Future<void> _pump(WidgetTester tester, TestServices fakes) async {
  tester.view.physicalSize = const Size(1440, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(TranslationScope(
    translations: Translations.english(),
    child: AdminApp(services: fakes.services, initialLocation: '/locations'),
  ));
  await tester.pumpAndSettle();
}

Finder _field(String label) => find.descendant(
  of: find.widgetWithText(JitanFieldLabel, label),
  matching: find.byType(TextField),
);

JitanPrimaryButton _primary(WidgetTester tester, String label) =>
    tester.widget<JitanPrimaryButton>(find.widgetWithText(JitanPrimaryButton, label).last);

ApiClientException _apiError(int status, String code, {String? field}) =>
    ApiClientException.server(status, ApiError(code: code, message: 'refused', field: field));

void main() {
  testWidgets('the list: name, address and area; the counts on the tabs, only an inactive one tagged', (tester) async {
    final fakes = TestServices();
    fakes.locations.locations.addAll([location(1, 'Almeco office'), location(2, 'Old depot', active: false, radius: 75)]);
    await _pump(tester, fakes);

    expect(find.text('Locations'), findsWidgets);
    expect(find.text('Rue du Progrès 12, 7700 Mouscron'), findsNWidgets(2));
    expect(find.text('75 m'), findsOneWidget);
    expect(find.text('Inactive'), findsNWidgets(2), reason: 'the tab and the tag after Old depot');
    expect(find.text('Active'), findsOneWidget, reason: 'the tab only: no Status column');
    expect(find.text('Status'), findsNothing);
    expect(find.text('2'), findsOneWidget, reason: 'All 2');
    expect(find.text('1'), findsNWidgets(2), reason: 'Active 1, Inactive 1');
  });

  testWidgets('search and status filter the list', (tester) async {
    final fakes = TestServices();
    fakes.locations.locations.addAll([location(1, 'Almeco office'), location(2, 'PCA workshop', street: 'Kortrijkstraat')]);
    await _pump(tester, fakes);

    await tester.enterText(find.byType(TextField).first, 'kortrijk');
    await tester.pumpAndSettle();
    expect(find.text('PCA workshop'), findsOneWidget);
    expect(find.text('Almeco office'), findsNothing);

    await tester.enterText(find.byType(TextField).first, 'nothing here');
    await tester.pumpAndSettle();
    expect(find.text('No matching locations'), findsOneWidget);
    expect(find.text('Try another name, street or city.'), findsOneWidget);
  });

  testWidgets('Inactive with none says so calmly', (tester) async {
    final fakes = TestServices();
    fakes.locations.locations.add(location(1, 'Almeco office'));
    await _pump(tester, fakes);

    await tester.tap(find.text('Inactive'));
    await tester.pumpAndSettle();
    expect(find.text('No inactive locations'), findsOneWidget);
    expect(find.text('Every location is in use.'), findsOneWidget);

    await tester.tap(find.text('All'));
    await tester.pumpAndSettle();
    expect(find.text('Almeco office'), findsOneWidget);
  });

  testWidgets('a location: its name as the title, Save only after a change', (tester) async {
    final fakes = TestServices();
    fakes.locations.locations.add(location(1, 'Almeco office'));
    await _pump(tester, fakes);
    await tester.tap(find.text('Almeco office'));
    await tester.pumpAndSettle();

    expect(find.text('Almeco office'), findsNWidgets(3), reason: 'the row, the title and the field');
    expect(find.text('Active'), findsNWidgets(2), reason: 'the tab and under the title');
    expect(find.text('Deactivate'), findsOneWidget, reason: 'quiet, beside Cancel and Save');
    expect(_primary(tester, 'Save').onPressed, isNull, reason: 'nothing changed');

    await tester.enterText(_field('Name'), 'Almeco office 2');
    await tester.pump();
    expect(_primary(tester, 'Save').onPressed, isNotNull);
    await tester.enterText(_field('Name'), 'Almeco office');
    await tester.pump();
    expect(_primary(tester, 'Save').onPressed, isNull, reason: 'back as it was');
  });

  testWidgets('the area: chosen freely up to 100 m, and its ends said under the slider', (tester) async {
    final fakes = TestServices();
    fakes.locations.locations.add(location(1, 'Almeco office'));
    await _pump(tester, fakes);
    await tester.tap(find.text('Almeco office'));
    await tester.pumpAndSettle();

    final slider = tester.widget<Slider>(find.byType(Slider));
    expect((slider.min, slider.max, slider.divisions, slider.value), (10, 100, 90, 50));
    expect(find.text('10 m'), findsOneWidget);
    expect(find.text('100 m'), findsOneWidget);
    expect(find.text('50–100 m works best'), findsOneWidget);

    slider.onChanged!(63);
    await tester.pump();
    expect(find.text('63 m'), findsOneWidget);
    expect(_primary(tester, 'Save').onPressed, isNotNull);
  });

  testWidgets('a location from before the limit says its own area; the slider is at its end', (tester) async {
    final fakes = TestServices();
    fakes.locations.locations.add(location(1, 'Old depot', radius: 200));
    await _pump(tester, fakes);
    await tester.tap(find.text('Old depot'));
    await tester.pumpAndSettle();

    expect(find.text('200 m'), findsNWidgets(2), reason: 'the row and the panel');
    expect(tester.widget<Slider>(find.byType(Slider)).value, 100);
    expect(_primary(tester, 'Save').onPressed, isNull, reason: 'nothing changed');
  });

  testWidgets('an inactive location says what that means', (tester) async {
    final fakes = TestServices();
    fakes.locations.locations.add(location(1, 'Old depot', active: false));
    await _pump(tester, fakes);
    await tester.tap(find.text('Old depot'));
    await tester.pumpAndSettle();

    expect(find.text('This location is inactive'), findsOneWidget);
    expect(find.text('Jitan doesn’t recognise employees here.'), findsOneWidget);
    expect(find.text('Reactivate'), findsOneWidget);
    expect(find.text('Deactivate'), findsNothing);
  });

  testWidgets('empty: one sentence and one action, no filters', (tester) async {
    await _pump(tester, TestServices());

    expect(find.text('No locations yet'), findsOneWidget);
    expect(find.byType(JitanSearchField), findsNothing);
    expect(find.widgetWithText(JitanPrimaryButton, 'Add location'), findsOneWidget);
  });

  testWidgets('a failed load says so and retries', (tester) async {
    final fakes = TestServices();
    fakes.locations.failList = _apiError(500, 'internal_error');
    await _pump(tester, fakes);
    expect(find.text('Unable to load locations. Try again →'), findsOneWidget);

    fakes.locations.failList = null;
    await tester.tap(find.text('Unable to load locations. Try again →'));
    await tester.pumpAndSettle();
    expect(find.text('No locations yet'), findsOneWidget);
  });

  testWidgets('from a company just added: Add location is open at once', (tester) async {
    final fakes = TestServices();
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(TranslationScope(
      translations: Translations.english(),
      child: MaterialApp(
        theme: JitanTheme.web(),
        home: Scaffold(body: LocationsScreen(api: fakes.locations, maps: fakeLocationMaps(), startAdding: true)),
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Or click the map to place the pin'), findsOneWidget);
  });

  testWidgets('add: the address finds the map, the pin can move, the server confirms', (tester) async {
    final fakes = TestServices();
    final geocoder = FakeGeocoder();
    fakes.locations.locations.add(location(1, 'PCA workshop'));
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(TranslationScope(
      translations: Translations.english(),
      child: MaterialApp(
        theme: JitanTheme.web(),
        home: Scaffold(body: LocationsScreen(api: fakes.locations, maps: fakeLocationMaps(geocoder: geocoder))),
      ),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(JitanPrimaryButton, 'Add location'));
    await tester.pumpAndSettle();
    expect(find.text('Or click the map to place the pin'), findsOneWidget);
    expect(_primary(tester, 'Add location').onPressed, isNull, reason: 'nothing filled in');

    await tester.enterText(_field('Name'), 'Almeco office');
    await tester.enterText(_field('Street'), 'Rue du Progrès');
    await tester.enterText(_field('Number'), '12');
    await tester.enterText(_field('Postcode'), '7700');
    await tester.enterText(_field('City'), 'Mouscron');
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(geocoder.searches, ['Rue du Progrès 12, 7700 Mouscron'], reason: 'once, after typing stops');
    expect(find.text('Drag the pin to the entrance'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('fake-map')));
    await tester.pumpAndSettle();
    await tester.enterText(_field('City'), 'Moeskroen');
    await tester.pump(const Duration(seconds: 1));
    expect(geocoder.searches, hasLength(1), reason: 'HR placed the pin: the address no longer moves it');

    await tester.tap(find.widgetWithText(JitanPrimaryButton, 'Add location').last);
    await tester.pumpAndSettle();

    final sent = fakes.locations.lastRequest!;
    expect((sent.name, sent.number, sent.radiusMeters, sent.point.latitude), ('Almeco office', '12', 50, 50.75));
    expect(find.text('Almeco office added.'), findsOneWidget);
    expect(find.text('2'), findsNWidgets(2), reason: 'All 2, Active 2');
  });

  group('Search an address', () {
    const waregem = AddressSuggestion(
      title: 'Industriepark 12',
      detail: '8790 Waregem, West Flanders, Belgium',
      street: 'Industriepark',
      number: '12',
      zipcode: '8790',
      city: 'Waregem',
      point: GeoPoint(latitude: 50.88, longitude: 3.42),
    );

    Future<FakeGeocoder> open(WidgetTester tester, {Location? existing}) async {
      final fakes = TestServices();
      final geocoder = FakeGeocoder();
      fakes.locations.locations.add(existing ?? location(1, 'PCA workshop'));
      tester.view.physicalSize = const Size(1440, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(TranslationScope(
        translations: Translations.english(),
        child: MaterialApp(
          theme: JitanTheme.web(),
          home: Scaffold(body: LocationsScreen(api: fakes.locations, maps: fakeLocationMaps(geocoder: geocoder))),
        ),
      ));
      await tester.pumpAndSettle();
      if (existing == null) {
        await tester.tap(find.widgetWithText(JitanPrimaryButton, 'Add location'));
      } else {
        await tester.tap(find.text(existing.name));
      }
      await tester.pumpAndSettle();
      return geocoder;
    }

    Finder search() => find.descendant(of: find.byType(AddressSearchField), matching: find.byType(TextField));

    testWidgets('picking a suggestion fills the address, places the pin and moves to Name', (tester) async {
      final geocoder = await open(tester);
      geocoder.suggestions = [
        waregem,
        const AddressSuggestion(
          title: 'Industriepark 12',
          detail: '2220 Heist-op-den-Berg, Antwerp, Belgium',
          street: 'Industriepark',
          number: '12',
          zipcode: '2220',
          city: 'Heist-op-den-Berg',
          point: GeoPoint(latitude: 51.06, longitude: 4.72),
        ),
      ];

      await tester.enterText(search(), 'In');
      await tester.pumpAndSettle();
      expect(geocoder.suggested, isEmpty, reason: 'two letters would match half the country');

      await tester.enterText(search(), 'Indus');
      await tester.pump(const Duration(milliseconds: 100));
      await tester.enterText(search(), 'Industriepark 12');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(geocoder.suggested, ['Industriepark 12'], reason: 'one search, once typing stops');
      expect(find.text('8790 Waregem, West Flanders, Belgium'), findsOneWidget);
      expect(find.text('2220 Heist-op-den-Berg, Antwerp, Belgium'), findsOneWidget);

      await tester.tap(find.text('8790 Waregem, West Flanders, Belgium'));
      await tester.pumpAndSettle();

      expect(tester.widget<TextField>(search()).controller!.text, 'Industriepark 12, 8790 Waregem');
      expect(
        [for (final label in ['Street', 'Number', 'Postcode', 'City']) tester.widget<TextField>(_field(label)).controller!.text],
        ['Industriepark', '12', '8790', 'Waregem'],
      );
      expect(find.text('Drag the pin to the entrance'), findsOneWidget);
      expect(find.text('2220 Heist-op-den-Berg, Antwerp, Belgium'), findsNothing, reason: 'the list is closed');
      expect(
        tester.state<EditableTextState>(find.descendant(of: _field('Name'), matching: find.byType(EditableText))).widget.focusNode.hasFocus,
        isTrue,
        reason: 'the name is what is left to type',
      );
      expect(geocoder.searches, isEmpty, reason: 'the filled fields do not search again');

      await tester.enterText(_field('Name'), 'Akwa Plus depot');
      await tester.pump();
      await tester.tap(find.widgetWithText(JitanPrimaryButton, 'Add location').last);
      await tester.pumpAndSettle();
      expect(find.text('Akwa Plus depot added.'), findsOneWidget);
    });

    testWidgets('Enter picks the first suggestion', (tester) async {
      final geocoder = await open(tester);
      geocoder.suggestions = [waregem];

      await tester.enterText(search(), 'Industriepark 12');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();

      expect(tester.widget<TextField>(_field('City')).controller!.text, 'Waregem');
    });

    testWidgets('nothing found: the map says so, and placing the pin is the way on', (tester) async {
      final geocoder = await open(tester);

      await tester.enterText(search(), 'Nowhere street 99');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(geocoder.suggested, ['Nowhere street 99']);
      expect(find.text('No address found. Place the pin on the map.'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('fake-map')));
      await tester.pump();
      expect(find.text('No address found. Place the pin on the map.'), findsNothing);
      expect(find.text('Drag the pin to the entrance'), findsOneWidget);
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('a click on the map fills in the address there, but never replaces one HR gave', (tester) async {
      final geocoder = await open(tester);
      geocoder.here = waregem;

      await tester.tap(find.byKey(const ValueKey('fake-map')));
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(geocoder.lookedUp, hasLength(1));
      expect(tester.widget<TextField>(_field('Street')).controller!.text, 'Industriepark');
      expect(tester.widget<TextField>(_field('City')).controller!.text, 'Waregem');

      await tester.tap(find.byKey(const ValueKey('fake-map')));
      await tester.pump(const Duration(seconds: 1));
      expect(geocoder.lookedUp, hasLength(1), reason: 'there is an address now: moving the pin leaves it');
    });

    testWidgets('a location has the search too, empty, and keeps its address until one is picked', (tester) async {
      final geocoder = await open(tester, existing: location(1, 'Almeco office'));
      geocoder.suggestions = [waregem];

      expect(tester.widget<TextField>(search()).controller!.text, isEmpty);
      expect(tester.widget<TextField>(_field('City')).controller!.text, 'Mouscron');
      expect(_primary(tester, 'Save').onPressed, isNull);

      await tester.enterText(search(), 'Industriepark 12');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      await tester.tap(find.text('8790 Waregem, West Flanders, Belgium'));
      await tester.pumpAndSettle();

      expect(tester.widget<TextField>(_field('City')).controller!.text, 'Waregem');
      expect(tester.widget<TextField>(_field('Name')).controller!.text, 'Almeco office', reason: 'the name stays');
      expect(_primary(tester, 'Save').onPressed, isNotNull);
    });
  });

  testWidgets('the keyboard starts on the address search, then Tab follows the form', (tester) async {
    final fakes = TestServices();
    fakes.locations.locations.add(location(1, 'PCA workshop'));
    await _pump(tester, fakes);
    await tester.tap(find.widgetWithText(JitanPrimaryButton, 'Add location'));
    await tester.pumpAndSettle();

    bool hasFocus(Finder field) =>
        tester.state<EditableTextState>(find.descendant(of: field, matching: find.byType(EditableText))).widget.focusNode.hasFocus;
    expect(hasFocus(find.byType(AddressSearchField)), isTrue, reason: 'an address is the first thing to give');
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();

    final order = <bool>[];
    for (final label in ['Name', 'Street', 'Number', 'Box', 'Postcode', 'City']) {
      order.add(tester.state<EditableTextState>(find.descendant(of: _field(label), matching: find.byType(EditableText))).widget.focusNode.hasFocus);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
    }
    expect(order, everyElement(isTrue));
  });

  testWidgets('a name in use is shown on the field and the dialog stays', (tester) async {
    final fakes = TestServices();
    fakes.locations.locations.add(location(1, 'Almeco office'));
    await _pump(tester, fakes);
    await tester.tap(find.text('Almeco office'));
    await tester.pumpAndSettle();

    await tester.enterText(_field('Name'), 'PCA workshop');
    await tester.pump();
    fakes.locations.failNext = _apiError(409, ApiErrorCode.duplicateLocationName, field: 'name');
    await tester.tap(find.widgetWithText(JitanPrimaryButton, 'Save'));
    await tester.pumpAndSettle();

    expect(find.text('This name is already in use.'), findsOneWidget);
    expect(find.widgetWithText(JitanPrimaryButton, 'Save'), findsOneWidget, reason: 'the pop-up stays');
  });

  testWidgets('edit: a row opens it, and saving reloads the list', (tester) async {
    final fakes = TestServices();
    fakes.locations.locations.add(location(1, 'Almeco office'));
    await _pump(tester, fakes);
    await tester.tap(find.text('Almeco office'));
    await tester.pumpAndSettle();

    await tester.enterText(_field('Name'), 'Almeco head office');
    await tester.pump();
    await tester.tap(find.widgetWithText(JitanPrimaryButton, 'Save'));
    await tester.pumpAndSettle();

    expect(fakes.locations.calls, contains('update 1'));
    expect(find.text('Almeco head office saved.'), findsOneWidget);
    expect(find.text('Almeco head office'), findsOneWidget);
  });

  testWidgets('deactivate asks first; reactivate does not', (tester) async {
    final fakes = TestServices();
    fakes.locations.locations.add(location(1, 'Almeco office'));
    await _pump(tester, fakes);
    await tester.tap(find.text('Almeco office'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Deactivate'));
    await tester.pumpAndSettle();
    expect(find.text('Deactivate Almeco office?'), findsOneWidget);
    expect(fakes.locations.calls, isNot(contains('deactivate 1')));

    await tester.tap(find.widgetWithText(JitanPrimaryButton, 'Deactivate'));
    await tester.pumpAndSettle();
    expect(fakes.locations.calls, contains('deactivate 1'));
    expect(find.text('Inactive'), findsNWidgets(2), reason: 'the tab and the tag');

    await tester.tap(find.text('Almeco office'));
    await tester.pumpAndSettle();
    expect(find.text('Inactive'), findsNWidgets(3), reason: 'the tab, the tag and the pop-up');
    await tester.tap(find.text('Reactivate'));
    await tester.pumpAndSettle();
    expect(fakes.locations.calls, contains('reactivate 1'));
    expect(find.text('Inactive'), findsOneWidget, reason: 'only the tab');
  });

  testWidgets('with no map token a new location cannot be placed, and the page says why', (tester) async {
    final fakes = TestServices();
    fakes.locations.locations.add(location(1, 'PCA workshop'));
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(TranslationScope(
      translations: Translations.english(),
      child: MaterialApp(
        theme: JitanTheme.web(),
        home: Scaffold(body: LocationsScreen(api: fakes.locations, maps: null)),
      ),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(JitanPrimaryButton, 'Add location'));
    await tester.pumpAndSettle();

    expect(find.text('The map is not set up yet.'), findsOneWidget);
    await tester.enterText(_field('Name'), 'Depot');
    await tester.enterText(_field('Street'), 'Kaai');
    await tester.pump();
    expect(_primary(tester, 'Add location').onPressed, isNull);
  });

  group('AddressGeocoder', () {
    test('finds the first match', () async {
      late Uri asked;
      final geocoder = AddressGeocoder('pk.test', httpClient: MockClient((request) async {
        asked = request.url;
        return http.Response('{"features":[{"geometry":{"coordinates":[3.2167,50.7436]}}]}', 200);
      }));

      final point = await geocoder.find('Rue du Progrès 12, Mouscron');

      expect((point?.latitude, point?.longitude), (50.7436, 3.2167));
      expect(asked.queryParameters['q'], 'Rue du Progrès 12, Mouscron');
    });

    const answer =
        '{"features":[{"geometry":{"coordinates":[3.4275,50.8817]},"properties":{"name":"Zuiderlaan 28",'
        '"place_formatted":"8790 Waregem, West Flanders, Belgium","context":{"address":{"address_number":"28",'
        '"street_name":"Zuiderlaan"},"postcode":{"name":"8790"},"place":{"name":"Waregem"}}}},'
        '{"geometry":{"coordinates":[3.5,51.0]},"properties":{"name":"Zuiderlaan","place_formatted":"9000 Gent, Belgium",'
        '"context":{"street":{"name":"Zuiderlaan"},"postcode":{"name":"9000"},"place":{"name":"Gent"}}}},'
        '{"geometry":{"coordinates":[3.5,51.0]},"properties":{"name":"Somewhere","context":{}}}]}';

    test('suggests the addresses that match, each with its parts', () async {
      late Uri asked;
      final geocoder = AddressGeocoder('pk.test', httpClient: MockClient((request) async {
        asked = request.url;
        return http.Response(answer, 200, headers: {'content-type': 'application/json; charset=utf-8'});
      }));

      final found = await geocoder.suggest('Zuiderlaan 2', near: const GeoPoint(latitude: 50.9, longitude: 3.4));

      expect(asked.path, '/search/geocode/v6/forward');
      expect(asked.queryParameters, containsPair('autocomplete', 'true'));
      expect(asked.queryParameters, containsPair('proximity', '3.4,50.9'));
      expect(found, hasLength(2), reason: 'an answer without a street is left out');
      expect(
        (found[0].title, found[0].street, found[0].number, found[0].zipcode, found[0].city, found[0].point.latitude),
        ('Zuiderlaan 28', 'Zuiderlaan', '28', '8790', 'Waregem', 50.8817),
      );
      expect(found[0].line, 'Zuiderlaan 28, 8790 Waregem');
      expect((found[1].street, found[1].number), ('Zuiderlaan', null), reason: 'a street without a number');
    });

    test('with no pin yet, the search starts from where HR is', () async {
      late Uri asked;
      final geocoder = AddressGeocoder('pk.test', httpClient: MockClient((request) async {
        asked = request.url;
        return http.Response('{"features":[]}', 200);
      }));

      expect(await geocoder.suggest('Zuiderlaan'), isEmpty);
      expect(asked.queryParameters, containsPair('proximity', 'ip'));
    });

    test('the address at a spot', () async {
      late Uri asked;
      final geocoder = AddressGeocoder('pk.test', httpClient: MockClient((request) async {
        asked = request.url;
        return http.Response(answer, 200, headers: {'content-type': 'application/json; charset=utf-8'});
      }));

      final found = await geocoder.at(const GeoPoint(latitude: 50.8817, longitude: 3.4275));

      expect(asked.path, '/search/geocode/v6/reverse');
      expect((asked.queryParameters['latitude'], asked.queryParameters['longitude']), ('50.8817', '3.4275'));
      expect(found?.title, 'Zuiderlaan 28');
    });

    test('a refused token or no network: no suggestions and no address, never an error', () async {
      final refused = AddressGeocoder('pk.test', httpClient: MockClient((_) async => http.Response('{}', 401)));
      final offline = AddressGeocoder('pk.test', httpClient: MockClient((_) async => throw http.ClientException('offline')));

      expect(await refused.suggest('Zuiderlaan'), isEmpty);
      expect(await offline.suggest('Zuiderlaan'), isEmpty);
      expect(await offline.at(const GeoPoint(latitude: 50, longitude: 3)), isNull);
    });

    for (final (what, response) in [
      ('no match', http.Response('{"features":[]}', 200)),
      ('a refused token', http.Response('{}', 401)),
      ('an unexpected answer', http.Response('{"features":[{"geometry":{}}]}', 200)),
      ('not JSON', http.Response('oops', 200)),
    ]) {
      test('$what: nothing found, never an error', () async {
        final geocoder = AddressGeocoder('pk.test', httpClient: MockClient((_) async => response));

        expect(await geocoder.find('Nowhere'), isNull);
      });
    }
  });
}
