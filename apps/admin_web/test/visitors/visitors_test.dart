import 'package:admin_web/src/visitors/visitors_screen.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jitan_api_client/jitan_api_client.dart';
import 'package:jitan_core/jitan_core.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../support/fake_visitors.dart';

/// HR's Visitors page (Figma `1758:2`, a visit `1758:252`).
void main() {
  late FakeVisitorsApi api;

  setUp(() {
    api = FakeVisitorsApi()
      ..visits = [
        visit(),
        visit(id: 2, name: 'Marc Peeters', company: null, host: 'Hanne Claes', plate: null, arrivalLocal: '09:15'),
        visit(id: 3, name: 'Lina Maes', company: 'Deltacool', host: 'Tom Dubois', arrivalLocal: '08:30', departureLocal: '10:05'),
        visit(
          id: 4,
          name: 'Anke Smets',
          company: null,
          host: 'Emma De Smet',
          isToday: false,
          day: '2026-12-15',
          arrivalLocal: '07:55',
          departureLocal: '08:40',
        ),
      ];
  });

  Future<void> pump(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      TranslationScope(
        translations: Translations.english(),
        child: MaterialApp(
          theme: JitanTheme.web(),
          home: Scaffold(body: VisitorsScreen(api: api)),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('opens on today: who came, for whom, when, and who is still inside', (tester) async {
    await pump(tester);

    expect(find.text('Sarah Johnson'), findsOneWidget);
    expect(find.text('Coolair'), findsOneWidget);
    expect(find.text('Kevin De Vos'), findsOneWidget);
    expect(find.text('09:48'), findsOneWidget);
    expect(find.text('Lina Maes'), findsOneWidget);
    expect(find.text('10:05'), findsOneWidget);
    expect(find.text('Here now'), findsNWidgets(3), reason: 'the tab and the two still inside');
    expect(find.text('Anke Smets'), findsNothing, reason: 'yesterday is under Earlier');
    expect(find.text('Add visitor'), findsNothing, reason: 'visitors check in at the tablet themselves');
  });

  testWidgets('Here now and Earlier, with the day on an earlier visit', (tester) async {
    await pump(tester);

    await tester.tap(find.text('Here now').first);
    await tester.pumpAndSettle();
    expect(find.text('Sarah Johnson'), findsOneWidget);
    expect(find.text('Marc Peeters'), findsOneWidget);
    expect(find.text('Lina Maes'), findsNothing);

    await tester.tap(find.text('Earlier'));
    await tester.pumpAndSettle();
    expect(find.text('Anke Smets'), findsOneWidget);
    expect(find.text('15 Dec, 07:55'), findsOneWidget);
    expect(find.text('Sarah Johnson'), findsNothing);
  });

  testWidgets('searches by visitor, company or who they came for', (tester) async {
    await pump(tester);

    await tester.enterText(find.byType(TextField).first, 'deltacool');
    await tester.pumpAndSettle();
    expect(find.text('Lina Maes'), findsOneWidget);
    expect(find.text('Sarah Johnson'), findsNothing);

    await tester.enterText(find.byType(TextField).first, 'hanne');
    await tester.pumpAndSettle();
    expect(find.text('Marc Peeters'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, 'nobody');
    await tester.pumpAndSettle();
    expect(find.text('No visitors found'), findsOneWidget);
  });

  testWidgets('a visit opens at the right; Check out follows the server and is gone for someone who left', (tester) async {
    await pump(tester);

    await tester.tap(find.text('Sarah Johnson'));
    await tester.pumpAndSettle();
    expect(find.text('Here now · arrived 09:48'), findsOneWidget);
    expect(find.text('0470 12 34 56'), findsOneWidget);
    expect(find.text('1-ABC-234'), findsOneWidget);
    expect(find.text('Not yet'), findsOneWidget);
    expect(find.text('Almeco Reception'), findsOneWidget);

    await tester.tap(find.text('Check out'));
    await tester.pumpAndSettle();

    expect(api.checkedOut, [1]);
    expect(find.text('Sarah Johnson is checked out'), findsOneWidget);
    expect(find.text('Here now'), findsNWidgets(2), reason: 'the tab and Marc');

    await tester.tap(find.text('Sarah Johnson'));
    await tester.pumpAndSettle();
    expect(find.text('Left at 10:05'), findsOneWidget);
    expect(find.text('Check out'), findsNothing);
  });

  testWidgets('the panel shows their face while the server keeps it, and their initials otherwise', (tester) async {
    api.visits = [visit(hasPhoto: true), visit(id: 2, name: 'Marc Peeters', company: null)];
    api.photos = {1: Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0])};
    await pump(tester);

    await tester.tap(find.text('Sarah Johnson'));
    await tester.pumpAndSettle();
    expect(api.photosAsked, [1]);
    final face = tester.widget<Image>(find.byType(Image));
    expect(face.semanticLabel, 'Photo of Sarah Johnson');
    expect((face.image as MemoryImage).bytes, api.photos[1]);
    await tester.tap(find.byIcon(Icons.close).last);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Marc Peeters'));
    await tester.pumpAndSettle();
    expect(api.photosAsked, [1], reason: 'no photo, so nothing is asked');
    expect(find.text('MP'), findsOneWidget);
  });

  testWidgets('HR removes a photo at the visitor’s request: asked first, then the initials', (tester) async {
    api.visits = [visit(hasPhoto: true)];
    api.photos = {1: Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0])};
    await pump(tester);
    await tester.tap(find.text('Sarah Johnson'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Remove photo'));
    await tester.pumpAndSettle();
    expect(find.text('Remove Sarah’s photo?'), findsOneWidget);
    expect(find.text('The photo is deleted now instead of after a week. The visit stays.'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(api.photosRemoved, isEmpty);
    expect(find.byType(Image), findsOneWidget);

    await tester.tap(find.text('Remove photo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove photo').last);
    await tester.pumpAndSettle();

    expect(api.photosRemoved, [1]);
    expect(find.text('Sarah Johnson’s photo is removed'), findsOneWidget);
    expect(find.byType(Image), findsNothing);
    expect(find.text('SJ'), findsOneWidget);
    expect(find.text('Remove photo'), findsNothing);
    expect(find.text('Here now · arrived 09:48'), findsOneWidget, reason: 'the visit stays');
  });

  testWidgets('a removal that fails says so in the pop-up and keeps the photo', (tester) async {
    api.visits = [visit(hasPhoto: true)];
    api.photos = {1: Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0])};
    api.failRemovePhoto = const ApiClientException.network('offline');
    await pump(tester);
    await tester.tap(find.text('Sarah Johnson'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Remove photo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove photo').last);
    await tester.pumpAndSettle();

    expect(find.text('Remove Sarah’s photo?'), findsOneWidget, reason: 'the pop-up stays');
    expect(api.photosRemoved, isEmpty);
    expect(find.textContaining('photo is removed'), findsNothing);
  });

  testWidgets('a check-out that fails says so and changes nothing', (tester) async {
    api.failCheckOut = const ApiClientException.network('offline');
    await pump(tester);

    await tester.tap(find.text('Sarah Johnson'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Check out'));
    await tester.pumpAndSettle();

    expect(find.text('That could not be saved. Try again.'), findsOneWidget);
    expect(find.text('Here now'), findsNWidgets(3));
  });

  testWidgets('nothing yet, and a list that could not be loaded', (tester) async {
    api.visits = [];
    await pump(tester);
    expect(find.text('No visitors yet'), findsOneWidget);

    api.fail = const ApiClientException.network('offline');
    await tester.pumpWidget(const SizedBox());
    await pump(tester);
    expect(find.text('Visitors could not be loaded.'), findsOneWidget);
  });
}
