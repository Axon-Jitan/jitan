import 'dart:convert';

import 'package:employee_mobile/src/device/device_settings.dart';
import 'package:employee_mobile/src/geofencing/automatic_registration.dart';
import 'package:employee_mobile/src/geofencing/geofence_event_handler.dart';
import 'package:employee_mobile/src/geofencing/location_watcher.dart';
import 'package:employee_mobile/src/geofencing/place_watcher.dart';
import 'package:employee_mobile/src/geofencing/workplace_presence.dart';
import 'package:employee_mobile/src/app/employee_app.dart';
import 'package:employee_mobile/src/profile/location_permission_screen.dart';
import 'package:employee_mobile/src/profile/registration_method_screen.dart';
import 'package:employee_mobile/src/today/today_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jitan_core/jitan_core.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../support/fake_jitan_server.dart';

class _FakeWatcher implements LocationWatcher {
  List<WatchedPlace>? watched;
  bool stopped = false;

  bool accept = true;

  @override
  int maxPlaces = 100;

  @override
  Future<bool> watch(List<WatchedPlace> places) async {
    watched = places;
    return accept;
  }

  @override
  Future<void> stop() async => stopped = true;
}

/// Thursday 22 October 2026.
void main() {
  late TestHarness h;
  late DateTime now;
  late WorkplacePresence presence;
  late GeofenceEventHandler handler;
  late FakedLocation location;

  setUp(() async {
    now = DateTime(2026, 10, 22, 8);
    h = TestHarness(clock: () => now);
    h.server.issuedTokens.add('stored-token');
    h.store.values
      ..['session.token'] = 'stored-token'
      ..['session.expiresAt'] = '2099-01-01T00:00:00.000Z';
    await h.session.restore();
    h.server.firstDay = false;
    presence = WorkplacePresence(h.store);
    location = FakedLocation()..faked = false;
    handler = GeofenceEventHandler(
      api: h.services.timeRegistrationsApi,
      activities: h.services.activityApi,
      presence: presence,
      reminder: h.reminder,
      trust: location,
      clock: () => now,
    );
  });

  group('the rules on the phone', () {
    test('arriving: stored after staying, at the moment of entering (D33)', () async {
      await handler.handle(GeofenceChange.entered, 7);
      expect(h.server.registrations, isEmpty, reason: 'driving past is not an arrival');

      now = now.add(const Duration(minutes: 5));
      await handler.handle(GeofenceChange.stayed, 7);

      final sent = h.server.registrations.single;
      expect((sent['boundary'], sent['method'], sent['addressId']), ('start', 'geofence', 7));
      expect(sent['at'], DateTime(2026, 10, 22, 8).toUtc().toIso8601String());
    });

    test('no stayed event: the app opening registers it, at the moment of entering', () async {
      await handler.handle(GeofenceChange.entered, 7);
      now = now.add(const Duration(hours: 1));

      await handler.catchUp();
      await handler.catchUp();

      final sent = h.server.registrations.single;
      expect(sent['at'], DateTime(2026, 10, 22, 8).toUtc().toIso8601String());
    });

    test('told twice that it entered: the first moment counts', () async {
      await handler.handle(GeofenceChange.entered, 7);
      now = now.add(const Duration(minutes: 3));
      await handler.handle(GeofenceChange.entered, 7);
      now = now.add(const Duration(minutes: 3));

      await handler.handle(GeofenceChange.stayed, 7);

      expect(h.server.registrations.single['at'], DateTime(2026, 10, 22, 8).toUtc().toIso8601String());
    });

    test('the app opening too soon registers nothing yet', () async {
      await handler.handle(GeofenceChange.entered, 7);
      now = now.add(const Duration(minutes: 4));

      await handler.catchUp();

      expect(h.server.registrations, isEmpty);
      expect(await presence.lastEntered(), isNotNull);
    });

    test('no stayed event: leaving after five minutes registers the start, then away', () async {
      await handler.handle(GeofenceChange.entered, 7);
      now = DateTime(2026, 10, 22, 12);

      await handler.handle(GeofenceChange.left, 7);

      expect(h.server.registrations.single['boundary'], 'start');
      expect(await presence.away(), isNotNull);
    });

    test('where the phone is now is kept from entering until leaving, for Switch', () async {
      expect(await presence.inside(), isNull);

      await handler.handle(GeofenceChange.entered, 7);
      now = now.add(const Duration(minutes: 5));
      await handler.handle(GeofenceChange.stayed, 7);
      expect(await presence.inside(), 7, reason: 'still there after the start is registered');

      await handler.handle(GeofenceChange.entered, 9);
      await handler.handle(GeofenceChange.left, 7);
      expect(await presence.inside(), 9, reason: 'leaving the first place doesn’t forget the next');

      await handler.handle(GeofenceChange.left, 9);
      expect(await presence.inside(), isNull);
    });

    group('a trip (D40)', () {
      const almeco = 7, client = 8, passed = 9;

      Future<void> leftAlmeco() async {
        h.server.registrations.add({'boundary': 'start', 'entry': 'now', 'at': DateTime(2026, 10, 22, 7).toUtc().toIso8601String()});
        await presence.left(almeco, DateTime(2026, 10, 22, 8));
      }

      test('left Almeco and stayed at a client: sent from leaving to arriving', () async {
        await leftAlmeco();
        now = DateTime(2026, 10, 22, 8, 45);
        await handler.handle(GeofenceChange.entered, client);
        now = now.add(const Duration(minutes: 5));
        await handler.handle(GeofenceChange.stayed, client);

        final trip = h.server.trips.single;
        expect((trip['fromAddressId'], trip['toAddressId']), (almeco, client));
        expect(trip['leftAt'], DateTime(2026, 10, 22, 8).toUtc().toIso8601String());
        expect(trip['arrivedAt'], DateTime(2026, 10, 22, 8, 45).toUtc().toIso8601String());
        expect(await presence.away(), isNull);
        expect(await presence.heldTrip(), isNull);
      });

      test('back at the place they left: no trip', () async {
        await leftAlmeco();
        await handler.handle(GeofenceChange.entered, almeco);
        now = now.add(const Duration(minutes: 5));
        await handler.handle(GeofenceChange.stayed, almeco);

        expect(h.server.trips, isEmpty);
      });

      test('driving past a location: still away from Almeco, and the trip still counts from there', () async {
        await leftAlmeco();
        now = DateTime(2026, 10, 22, 8, 20);
        await handler.handle(GeofenceChange.entered, passed);
        now = now.add(const Duration(minutes: 1));
        await handler.handle(GeofenceChange.left, passed);

        final away = await presence.away();
        expect(away?.addressId, almeco);
        expect(away?.leftAt, DateTime(2026, 10, 22, 8).toUtc());

        now = DateTime(2026, 10, 22, 8, 45);
        await handler.handle(GeofenceChange.entered, client);
        now = now.add(const Duration(minutes: 5));
        await handler.handle(GeofenceChange.stayed, client);

        expect(h.server.trips.single['fromAddressId'], almeco);
      });

      test('no signal on arrival: kept, and sent when the app opens', () async {
        await leftAlmeco();
        await handler.handle(GeofenceChange.entered, client);
        now = now.add(const Duration(minutes: 5));
        h.server.dropNext.add('/me/activity/trip');
        await handler.handle(GeofenceChange.stayed, client);
        expect(await presence.heldTrip(), isNotNull);

        await handler.catchUp();

        expect(h.server.trips, hasLength(1));
        expect(await presence.heldTrip(), isNull);
      });

      test('a server failure keeps the trip, and it is sent later (review 2026-11-16)', () async {
        await leftAlmeco();
        await handler.handle(GeofenceChange.entered, client);
        now = now.add(const Duration(minutes: 5));
        h.server.failTrips = 1;
        await handler.handle(GeofenceChange.stayed, client);
        expect(await presence.heldTrip(), isNotNull, reason: 'a 503 is not a refusal');

        await handler.catchUp();

        expect(h.server.trips, hasLength(1));
        expect(await presence.heldTrip(), isNull);
      });

      test('a second trip never replaces one not sent yet; both go, oldest first', () async {
        final first = TripRequest(fromAddressId: almeco, toAddressId: client, leftAt: DateTime.utc(2026, 10, 22, 6), arrivedAt: DateTime.utc(2026, 10, 22, 6, 30));
        final second = TripRequest(fromAddressId: client, toAddressId: almeco, leftAt: DateTime.utc(2026, 10, 22, 9), arrivedAt: DateTime.utc(2026, 10, 22, 9, 30));
        await presence.holdTrip(first);
        await presence.holdTrip(second);

        await handler.catchUp();

        expect([for (final t in h.server.trips) t['fromAddressId']], [almeco, client]);
        expect(await presence.heldTrip(), isNull);
      });

      test('refused by the server: not sent again', () async {
        await leftAlmeco();
        await handler.handle(GeofenceChange.entered, client);
        now = now.add(const Duration(minutes: 5));
        h.server.refuseTrips = true;
        await handler.handle(GeofenceChange.stayed, client);

        expect(await presence.heldTrip(), isNull);
      });
    });

    test('entering and leaving at once registers nothing', () async {
      await handler.handle(GeofenceChange.entered, 7);
      await handler.handle(GeofenceChange.left, 7);

      expect(h.server.registrations, isEmpty);
      expect(await presence.away(), isNull, reason: 'no day is running');
    });

    test('leaving during the day is remembered, not registered (D32)', () async {
      await presence.savePlaces([WatchedPlace.of(_almeco)]);
      await handler.handle(GeofenceChange.entered, 7);
      now = now.add(const Duration(minutes: 5));
      await handler.handle(GeofenceChange.stayed, 7);

      now = DateTime(2026, 10, 22, 12, 3);
      await handler.handle(GeofenceChange.left, 7);

      final away = await presence.away();
      expect((away?.name, away?.leftAt.toLocal()), ('Almeco office', now));
      expect(h.server.registrations, hasLength(1), reason: 'only the start');
    });

    test('back at any recognised location: no longer away, and no reminder', () async {
      await presence.left(7, now);
      h.reminder.scheduled = now;

      await handler.handle(GeofenceChange.entered, 8);

      expect(await presence.away(), isNull);
      expect(h.reminder.scheduled, isNull);
    });

    test('leaving during the day sets the reminder for an hour later (D32)', () async {
      h.server.registrations.add({'boundary': 'start', 'entry': 'now', 'at': now.toUtc().toIso8601String()});
      now = DateTime(2026, 10, 22, 12, 3);

      await handler.handle(GeofenceChange.left, 7);

      expect(h.reminder.scheduled, DateTime(2026, 10, 22, 13, 3));
    });
  });

  group('turning detection on', () {
    late _FakeWatcher watcher;
    late AutomaticRegistration automatic;

    setUp(() {
      watcher = _FakeWatcher();
      h.server.locations = [_almeco];
      automatic = AutomaticRegistration(
        settings: h.services.settings,
        permissions: h.permissions,
        places: PlaceWatcher(locations: h.services.locationsApi, watcher: watcher, presence: presence, clock: () => now),
        watcher: watcher,
        presence: presence,
        reminder: h.reminder,
        events: handler,
      );
    });

    test('on Automatic with permission: the recognised locations are watched', () async {
      await h.services.settings.setRegistrationMethod(RegistrationMethod.automatic);

      await automatic.start();

      expect(watcher.watched?.single.name, 'Almeco office');
      expect(await presence.nameOf(7), 'Almeco office');
    });

    test('no longer on Automatic: where the phone is, is forgotten', () async {
      await presence.nowInside(7);
      await h.services.settings.setRegistrationMethod(RegistrationMethod.manual);

      await automatic.start();

      expect(await presence.inside(), isNull);
    });

    test('the phone refuses: remembered for Location permission; accepted later: forgotten', () async {
      await h.services.settings.setRegistrationMethod(RegistrationMethod.automatic);
      watcher.accept = false;
      await automatic.start();
      expect(await presence.geofencesRefused(), true);

      watcher.accept = true;
      await automatic.start();
      expect(await presence.geofencesRefused(), false);
    });

    test('on QR / manual: nothing is watched', () async {
      await h.services.settings.setRegistrationMethod(RegistrationMethod.manual);

      await automatic.start();

      expect((watcher.watched, watcher.stopped), (null, true));
    });

    test('without background permission: nothing is watched', () async {
      await h.services.settings.setRegistrationMethod(RegistrationMethod.automatic);
      h.permissions.backgroundLocationGranted = false;

      await automatic.start();

      expect((watcher.watched, watcher.stopped), (null, true), reason: 'taken away later: nothing keeps watching');
    });
  });

  group('Profile / Registration method (Figma 94:2)', () {
    late _FakeWatcher watcher;
    late var changes = 0;

    Future<void> open(WidgetTester tester) async {
      watcher = _FakeWatcher();
      tester.view.physicalSize = const Size(1170, 2532);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await h.services.settings.setRegistrationMethod(RegistrationMethod.manual);
      await tester.pumpWidget(TranslationScope(
        translations: Translations.english(),
        child: MaterialApp(
          theme: JitanTheme.light(),
          home: RegistrationMethodScreen(
            settings: h.services.settings,
            permissions: h.permissions,
            onChanged: () async => changes++,
            bottomBar: const SizedBox.shrink(),
          ),
        ),
      ));
      await tester.pumpAndSettle();
      expect(watcher.watched, isNull);
    }

    JitanMobileButton save(WidgetTester tester) => tester.widget(find.byType(JitanMobileButton));

    testWidgets('Save stays off until the method changes, then asks for location', (tester) async {
      changes = 0;
      await open(tester);
      expect(find.text('Current'), findsOneWidget);
      expect(save(tester).onPressed, isNull);

      await tester.tap(find.text('Automatic'));
      await tester.pump();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      expect(await h.services.settings.registrationMethod(), RegistrationMethod.automatic);
      expect(h.permissions.asked, ['location', 'background location']);
      expect(changes, 1);
    });

    testWidgets('QR is its own choice (D49): no location asked, Home will offer Show my QR', (tester) async {
      changes = 0;
      await open(tester);
      expect(find.text('In the app'), findsOneWidget);

      await tester.tap(find.text('QR at a Jitan Terminal'));
      await tester.pump();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      expect(await h.services.settings.registrationMethod(), RegistrationMethod.qr);
      expect(h.permissions.asked, isEmpty);
      expect(changes, 1);
    });

    testWidgets('location refused: the method stays and the screen says why', (tester) async {
      changes = 0;
      await open(tester);
      h.permissions.backgroundLocationGranted = false;

      await tester.tap(find.text('Automatic'));
      await tester.pump();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      expect(await h.services.settings.registrationMethod(), RegistrationMethod.manual);
      expect(find.text('Automatic registration requires location permission.'), findsOneWidget);
      expect(changes, 0);
    });
  });

  group('We need one answer (Figma 19:76)', () {
    Future<void> settle(WidgetTester tester) async {
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    Future<void> leftAnHourAgo(WidgetTester tester) async {
      h.server.registrations.add({'boundary': 'start', 'entry': 'now', 'at': DateTime(2026, 10, 22, 8).toUtc().toIso8601String()});
      await presence.savePlaces([WatchedPlace.of(_almeco)]);
      await presence.left(7, DateTime(2026, 10, 22, 12, 3));
      now = DateTime(2026, 10, 22, 13, 3);
      tester.view.physicalSize = const Size(1170, 2532);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(EmployeeApp(services: h.services));
      await settle(tester);
    }

    Map<String, Object?> sent(int i) => h.server.registrations[i];
    final leftUtc = DateTime(2026, 10, 22, 12, 3).toUtc().toIso8601String();

    testWidgets('fifty-nine minutes: not yet', (tester) async {
      h.server.registrations.add({'boundary': 'start', 'entry': 'now', 'at': DateTime(2026, 10, 22, 8).toUtc().toIso8601String()});
      await presence.left(7, DateTime(2026, 10, 22, 12, 3));
      now = DateTime(2026, 10, 22, 13, 2);
      tester.view.physicalSize = const Size(1170, 2532);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(EmployeeApp(services: h.services));
      await settle(tester);

      expect(find.text('What happened?'), findsNothing);
      expect(find.text('You’re away'), findsOneWidget);
    });

    testWidgets('an hour away: the four answers, where and when they left', (tester) async {
      await leftAnHourAgo(tester);

      expect(find.text('What happened?'), findsOneWidget);
      expect(find.text('You left Almeco office at 12:03 and haven’t reached another work location.'), findsOneWidget);
      for (final answer in ['Finished work', 'Break / personal', 'Travelling for work', 'Other']) {
        expect(find.text(answer), findsOneWidget);
      }
    });

    testWidgets('Finished work: a finish at the time they left', (tester) async {
      await leftAnHourAgo(tester);

      await tester.tap(find.text('Finished work'));
      await settle(tester);

      expect((sent(1)['boundary'], sent(1)['method'], sent(1)['at'], sent(1)['addressId']), ('finish', 'geofence', leftUtc, 7));
      expect(await presence.away(), isNull);
      expect(find.textContaining('Your day is done'), findsOneWidget);
    });

    testWidgets('Break / personal: the finish is stored and they stay away, unasked', (tester) async {
      await leftAnHourAgo(tester);

      await tester.tap(find.text('Break / personal'));
      await settle(tester);

      expect((sent(1)['boundary'], sent(1)['at']), ('finish', leftUtc));
      expect(find.text('You’re away'), findsOneWidget);
      expect((await presence.away())?.onBreak, true);
    });

    testWidgets('Travelling for work: their own time and reason go to HR', (tester) async {
      await leftAnHourAgo(tester);

      await tester.tap(find.text('Travelling for work'));
      await settle(tester);
      await tester.enterText(find.byType(TextField).last, 'Drove to the client');
      await tester.pump();
      await tester.tap(find.byType(JitanMobileButton).last);
      await settle(tester);

      expect((sent(1)['boundary'], sent(1)['entry']), ('finish', 'now'));
      expect((sent(2)['boundary'], sent(2)['entry'], sent(2)['reason']), ('finish', 'corrected', 'Drove to the client'));
      expect(await presence.away(), isNull);
    });
  });

  group('Profile / Location access (Figma 1612:120)', () {
    Future<void> open(WidgetTester tester) async {
      tester.view.physicalSize = const Size(1170, 2532);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(TranslationScope(
        translations: Translations.english(),
        child: MaterialApp(
          theme: JitanTheme.light(),
          home: LocationPermissionScreen(permissions: h.permissions, presence: presence, bottomBar: const SizedBox.shrink()),
        ),
      ));
      await tester.pumpAndSettle();
    }

    testWidgets('all allowed: both rows say so, what location is used for, settings as a quiet link', (tester) async {
      await open(tester);

      expect(find.text('Allowed'), findsNWidgets(2));
      expect(find.text('No live tracking'), findsOneWidget);
      expect(find.widgetWithText(JitanMobileButton, 'Open phone settings'), findsNothing);
      expect(find.text('Open phone settings'), findsOneWidget);
    });

    testWidgets('not allowed: says so and opens the phone settings', (tester) async {
      h.permissions
        ..grantLocation = false
        ..backgroundLocationGranted = false;
      await open(tester);

      expect(find.text('Off'), findsNWidgets(2));
      expect(find.text('Automatic registration can’t work until you allow location all the time.'), findsOneWidget);
      await tester.tap(find.widgetWithText(JitanMobileButton, 'Open phone settings'));
      expect(h.permissions.asked, contains('settings'));
    });

    testWidgets('the rows can be tapped: the system asks while it still may, otherwise the phone settings open', (tester) async {
      h.permissions
        ..grantLocation = false
        ..backgroundLocationGranted = false;
      await open(tester);

      // Never refused for good: the system prompt, no settings.
      await tester.tap(find.text('Location'));
      await tester.pumpAndSettle();
      expect(h.permissions.asked, ['location']);

      // "While Jitan is closed" asks for location first, then in the background.
      h.permissions
        ..asked.clear()
        ..grantLocation = true;
      await tester.pumpWidget(const SizedBox.shrink()); // a fresh page reads the new state
      await open(tester);
      await tester.tap(find.text('While Jitan is closed'));
      await tester.pumpAndSettle();
      expect(h.permissions.asked, ['background location']);

      // Refused for good: only the phone's settings can allow it.
      h.permissions
        ..asked.clear()
        ..grantLocation = false
        ..locationBlocked = true;
      await tester.pumpWidget(const SizedBox.shrink());
      await open(tester);
      await tester.tap(find.text('Location'));
      await tester.pumpAndSettle();
      expect(h.permissions.asked, ['settings']);
    });

    testWidgets('allowed: a tap opens the phone settings, where it can be turned off', (tester) async {
      await open(tester);

      await tester.tap(find.text('While Jitan is closed'));
      await tester.pumpAndSettle();
      expect(h.permissions.asked, ['settings']);
    });

    testWidgets('the phone refused the geofences: names the setting', (tester) async {
      await presence.setGeofencesRefused(true);
      await open(tester);

      expect(find.text('Allowed'), findsNWidgets(2));
      expect(find.widgetWithText(JitanMobileButton, 'Open phone settings'), findsOneWidget);
      expect(find.text('Turn on Location Accuracy in your phone’s location settings.'), findsOneWidget);
    });
  });

  group('Temporarily away (Figma 19:52)', () {
    Future<void> startApp(WidgetTester tester) async {
      tester.view.physicalSize = const Size(1170, 2532);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(EmployeeApp(services: h.services));
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    testWidgets('while the day runs: how long, since when, and no action needed', (tester) async {
      h.server.registrations.add({'boundary': 'start', 'entry': 'now', 'at': DateTime(2026, 10, 22, 8).toUtc().toIso8601String()});
      await presence.savePlaces([WatchedPlace.of(_almeco)]);
      await presence.left(7, DateTime(2026, 10, 22, 12, 3));
      now = DateTime(2026, 10, 22, 12, 21);

      await startApp(tester);

      expect(find.text('You’re away'), findsOneWidget);
      expect(find.text('You left Almeco office at 12:03. Your workday is still open.'), findsOneWidget);
      expect(find.text('18 min · No action needed yet'), findsOneWidget, reason: 'the line under the clock');
      expect(find.text('Finish work'), findsNothing);
    });

    testWidgets('a day that is not running is never shown as away', (tester) async {
      await presence.left(7, DateTime(2026, 10, 22, 7));

      await startApp(tester);

      expect(find.text('You’re away'), findsNothing);
      expect(await presence.away(), isNull, reason: 'cleared');
    });
  });
  group('trips waiting, app and background at once (review 2026-11-16)', () {
    test('two trips held at the same moment are both kept', () async {
      final presence = WorkplacePresence(MemorySecureStore());

      await Future.wait([presence.holdTrip(_trip(6)), presence.holdTrip(_trip(9))]);

      expect([for (final t in await presence.heldTrips()) t.leftAt], [_trip(6).leftAt, _trip(9).leftAt]);
    });

    test('confirming a trip removes that one only, never the next', () async {
      final presence = WorkplacePresence(MemorySecureStore());
      await presence.holdTrip(_trip(6));
      await presence.holdTrip(_trip(9));

      await presence.clearHeldTrip(_trip(6));
      await presence.clearHeldTrip(_trip(6)); // a second sender confirming it again

      expect([for (final t in await presence.heldTrips()) t.leftAt], [_trip(9).leftAt]);
    });

    test('a trip stored the old way is still sent', () async {
      final store = MemorySecureStore();
      store.values['presence.trips'] = jsonEncode([_trip(6).toJson()]);
      store.values['presence.trip'] = jsonEncode(_trip(9).toJson());
      final presence = WorkplacePresence(store);

      expect([for (final t in await presence.heldTrips()) t.leftAt], [_trip(6).leftAt, _trip(9).leftAt]);
      expect(store.values.containsKey('presence.trips'), isFalse);
    });
  });

  group('another employee signs in on this phone (review 2026-11-16)', () {
    test('what the phone remembered for the first one is dropped, never sent for the second', () async {
      final presence = WorkplacePresence(MemorySecureStore());
      await presence.belongTo('KDV');
      await presence.entered(7, DateTime(2026, 10, 22, 8));
      await presence.left(7, DateTime(2026, 10, 22, 9));
      await presence.holdTrip(TripRequest(fromAddressId: 7, toAddressId: 8, leftAt: DateTime.utc(2026, 10, 22, 7), arrivedAt: DateTime.utc(2026, 10, 22, 7, 30)));

      await presence.belongTo('SBW');

      expect(await presence.lastEntered(), isNull);
      expect(await presence.away(), isNull);
      expect(await presence.heldTrip(), isNull);
    });

    test('events stored before owners were kept are dropped at the first sign-in', () async {
      final store = MemorySecureStore();
      final presence = WorkplacePresence(store);
      await presence.entered(7, DateTime(2026, 10, 22, 8));
      store.values['presence.trip'] = jsonEncode(_trip(6).toJson());

      await presence.belongTo('SBW');

      expect(await presence.lastEntered(), isNull);
      expect(await presence.heldTrip(), isNull);
    });

    test('the same employee signing in again keeps theirs', () async {
      final presence = WorkplacePresence(MemorySecureStore());
      await presence.belongTo('KDV');
      await presence.entered(7, DateTime(2026, 10, 22, 8));

      await presence.belongTo('KDV');

      expect(await presence.lastEntered(), isNotNull);
    });
  });

  group('a faked location (2026-12-22)', () {
    test('entered while faked: the arrival says so; nothing is refused', () async {
      location.faked = true;
      await handler.handle(GeofenceChange.entered, 7);
      location.faked = false;
      now = now.add(const Duration(minutes: 5));
      await handler.handle(GeofenceChange.stayed, 7);

      final sent = h.server.registrations.single;
      expect((sent['boundary'], sent['method'], sent['locationFaked']), ('start', 'geofence', true));
    });

    test('entered as usual: no flag, even if the location is faked later', () async {
      await handler.handle(GeofenceChange.entered, 7);
      location.faked = true;
      now = now.add(const Duration(minutes: 5));
      await handler.handle(GeofenceChange.stayed, 7);

      expect(h.server.registrations.single.containsKey('locationFaked'), isFalse);
    });

    test('kept with the arrival while it waits to be sent, and gone after leaving', () async {
      location.faked = true;
      await handler.handle(GeofenceChange.entered, 7);
      h.server.dropNext.add('/me/time-registrations');
      now = now.add(const Duration(minutes: 5));
      await handler.handle(GeofenceChange.stayed, 7);
      expect(h.server.registrations, isEmpty);
      expect(await presence.wasFaked(7), isFalse, reason: 'cleared with the moment of entering');

      await handler.catchUp();
      expect(h.server.registrations.single['locationFaked'], true);
    });
  });

  group('geofencing review, 2026-12-22', () {
    test('two overlapping locations: entering the second keeps the first one\'s moment', () async {
      await handler.handle(GeofenceChange.entered, 7);
      now = now.add(const Duration(minutes: 1));
      await handler.handle(GeofenceChange.entered, 8);
      now = now.add(const Duration(minutes: 5));

      await handler.handle(GeofenceChange.stayed, 7);

      expect(h.server.registrations.single['at'], DateTime(2026, 10, 22, 8).toUtc().toIso8601String());
      expect(await presence.enteredAt(8), isNotNull, reason: 'the second one still counts on its own');
    });

    test('stayed without having seen the arrival: nothing is registered, no time is guessed', () async {
      await handler.handle(GeofenceChange.stayed, 7);

      expect(h.server.registrations, isEmpty);
    });

    test('an arrival with no signal is kept, and sent when the app opens', () async {
      await handler.handle(GeofenceChange.entered, 7);
      now = now.add(const Duration(minutes: 5));
      h.server.dropNext.add('/me/time-registrations');

      await handler.handle(GeofenceChange.stayed, 7);
      expect(h.server.registrations, isEmpty);
      expect(await presence.heldArrivals(), hasLength(1));

      await handler.catchUp();

      expect(h.server.registrations.single['at'], DateTime(2026, 10, 22, 8).toUtc().toIso8601String());
      expect(await presence.heldArrivals(), isEmpty);
    });

    test('an arrival while the session has expired is kept for when they sign in again', () async {
      await handler.handle(GeofenceChange.entered, 7);
      now = now.add(const Duration(minutes: 5));
      h.server.issuedTokens.clear();

      await handler.handle(GeofenceChange.stayed, 7);
      expect(await presence.heldArrivals(), hasLength(1));

      h.server.issuedTokens.add('stored-token');
      await handler.catchUp();
      expect(h.server.registrations, hasLength(1));
    });

    test('leaving with no signal: "What happened?" only for a day the phone saw running', () async {
      h.server.dropNext.add('/me/today');
      await handler.handle(GeofenceChange.left, 7);
      expect(h.reminder.scheduled, isNull, reason: 'no day seen running');

      await presence.setWorkingOn(now, running: true);
      now = DateTime(2026, 10, 22, 12, 3);
      h.server.dropNext.add('/me/today');
      await handler.handle(GeofenceChange.left, 7);
      expect(h.reminder.scheduled, DateTime(2026, 10, 22, 13, 3));
    });

    test('an unanswered leaving from the day before is still asked about while that day is open', () async {
      h.server.registrations.add({'boundary': 'start', 'entry': 'now', 'at': DateTime(2026, 10, 22, 8).toUtc().toIso8601String()});
      await presence.left(7, DateTime(2026, 10, 22, 17));
      now = DateTime(2026, 10, 23, 8);
      final today = TodayController(h.services.timeRegistrationsApi, presence: presence, reminder: h.reminder, onSessionEnded: () {}, clock: () => now);

      await today.load();

      expect(today.away?.leftAt.toLocal(), DateTime(2026, 10, 22, 17));
    });

    test('the day before finished since: the leaving is forgotten', () async {
      h.server.registrations
        ..add({'boundary': 'start', 'entry': 'now', 'at': DateTime(2026, 10, 22, 8).toUtc().toIso8601String()})
        ..add({'boundary': 'finish', 'entry': 'now', 'at': DateTime(2026, 10, 22, 17).toUtc().toIso8601String()});
      await presence.left(7, DateTime(2026, 10, 22, 17));
      now = DateTime(2026, 10, 23, 8);
      final today = TodayController(h.services.timeRegistrationsApi, presence: presence, reminder: h.reminder, onSessionEnded: () {}, clock: () => now);

      await today.load();

      expect((today.away, await presence.away()), (null, null));
    });

    test('more than 24 hours: the leaving is forgotten, the server would refuse the answer', () async {
      h.server.registrations.add({'boundary': 'start', 'entry': 'now', 'at': DateTime(2026, 10, 22, 8).toUtc().toIso8601String()});
      await presence.left(7, DateTime(2026, 10, 22, 7));
      now = DateTime(2026, 10, 23, 8);
      final today = TodayController(h.services.timeRegistrationsApi, presence: presence, reminder: h.reminder, onSessionEnded: () {}, clock: () => now);

      await today.load();

      expect(today.away, isNull);
    });

    test('arriving the next morning keeps the question about the day before, and is no trip', () async {
      await presence.left(7, DateTime(2026, 10, 21, 17));

      await handler.handle(GeofenceChange.entered, 8);

      expect((await presence.away())?.addressId, 7);
      expect(await presence.tripOrigin(), isNull);
    });

    testWidgets('the question says it was yesterday', (tester) async {
      h.server.registrations.add({'boundary': 'start', 'entry': 'now', 'at': DateTime(2026, 10, 22, 8).toUtc().toIso8601String()});
      await presence.savePlaces([WatchedPlace.of(_almeco)]);
      await presence.left(7, DateTime(2026, 10, 22, 17));
      now = DateTime(2026, 10, 23, 8);
      tester.view.physicalSize = const Size(1170, 2532);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(EmployeeApp(services: h.services));
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }

      expect(find.text('You left Almeco office yesterday at 17:00 and haven’t reached another work location.'), findsOneWidget);
    });

    test('signing out stops watching and takes back the question', () async {
      final watcher = _FakeWatcher();
      final automatic = AutomaticRegistration(
        settings: h.services.settings,
        permissions: h.permissions,
        places: PlaceWatcher(locations: h.services.locationsApi, watcher: watcher, presence: presence),
        watcher: watcher,
        presence: presence,
        reminder: h.reminder,
        events: handler,
      );
      await presence.nowInside(7);
      h.reminder.scheduled = now;

      await automatic.stop();

      expect((watcher.stopped, await presence.inside(), h.reminder.scheduled), (true, null, null));
    });

    group('which places the phone watches', () {
      WatchedPlace place(int id, double lat) =>
          WatchedPlace(id: id, name: 'P$id', point: GeoPoint(latitude: lat, longitude: 3), radiusMeters: 50);

      test('more than the phone takes: the nearest to where it was last seen', () {
        final places = [place(1, 51), place(2, 50.71), place(3, 50.0), place(4, 50.7)];

        final chosen = PlaceWatcher.nearestFirst(places, const GeoPoint(latitude: 50.7, longitude: 3), 2);

        expect(chosen.map((p) => p.id), [4, 2]);
      });

      test('within the limit, or nowhere seen yet: as the server sent them', () {
        final places = [place(1, 51), place(2, 50.71), place(3, 50.0)];

        expect(PlaceWatcher.nearestFirst(places, const GeoPoint(latitude: 50.7, longitude: 3), 5).map((p) => p.id), [1, 2, 3]);
        expect(PlaceWatcher.nearestFirst(places, null, 2).map((p) => p.id), [1, 2]);
      });

      test('the background loads them again only every few hours', () async {
        final watcher = _FakeWatcher();
        h.server.locations = [_almeco];
        final places = PlaceWatcher(locations: h.services.locationsApi, watcher: watcher, presence: presence, clock: () => now);

        await places.refreshIfDue();
        expect(watcher.watched?.single.id, 7);

        watcher.watched = null;
        now = now.add(const Duration(hours: 1));
        await places.refreshIfDue();
        expect(watcher.watched, isNull, reason: 'loaded an hour ago');

        now = now.add(PlaceWatcher.refreshEvery);
        await places.refreshIfDue();
        expect(watcher.watched, isNotNull);
      });
    });
  });
}

const _almeco = Location(
  id: 7,
  name: 'Almeco office',
  street: 'Rue du Progrès',
  point: GeoPoint(latitude: 50.7, longitude: 3.2),
  radiusMeters: 50,
  isActive: true,
);

/// A trip from Almeco (7) to a client (8), leaving at [hour] UTC.
TripRequest _trip(int hour) => TripRequest(
  fromAddressId: 7,
  toAddressId: 8,
  leftAt: DateTime.utc(2026, 10, 22, hour),
  arrivedAt: DateTime.utc(2026, 10, 22, hour, 30),
);
