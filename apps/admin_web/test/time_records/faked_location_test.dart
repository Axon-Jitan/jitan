import 'package:admin_web/src/time_records/time_record_dialog.dart';
import 'package:admin_web/src/time_records/time_record_timeline.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jitan_core/jitan_core.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

const _faked = 'Location may be faked';

TimeRecordTime _start({required bool faked}) => TimeRecordTime(
  actualId: 1,
  actual: DateTime.utc(2026, 12, 21, 10, 19),
  rounded: DateTime.utc(2026, 12, 21, 10, 30),
  method: TimeRecordMethod.geofence,
  enteredByHand: false,
  actualLocal: '11:19',
  roundedLocal: '11:30',
  locationMayBeFaked: faked,
);

Future<void> _pump(WidgetTester tester, Widget child) async {
  tester.view.physicalSize = const Size(1440, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(TranslationScope(
    translations: Translations.english(),
    child: MaterialApp(theme: JitanTheme.web(), home: Scaffold(body: child)),
  ));
}

void main() {
  for (final faked in [true, false]) {
    testWidgets('an automatic start ${faked ? 'the phone said may be faked says so, in amber' : 'shows no such line'} '
        '(2026-12-22)', (tester) async {
      final day = TimeRecordDay(
        employeeId: 2,
        employeeCode: 'KDV',
        date: DateTime.utc(2026, 12, 21),
        status: TimeRecordStatus.working,
        start: _start(faked: faked),
      );

      await _pump(tester, TimeRecordDialog(day: day, mayCorrect: false));

      expect(find.text('Automatic'), findsOneWidget);
      expect(find.text(_faked), faked ? findsOneWidget : findsNothing);
      if (faked) expect(tester.widget<Text>(find.text(_faked)).style?.color, JitanColors.warning);
    });
  }

  testWidgets('what happened marks the registration, also a start back from time away', (tester) async {
    TimeRecordEvent event(String at, RegistrationBoundary boundary, {bool faked = false}) => TimeRecordEvent(
      atLocal: at,
      boundary: boundary,
      kind: TimeRecordEventKind.registered,
      active: true,
      method: TimeRecordMethod.geofence,
      locationMayBeFaked: faked,
    );

    await _pump(
      tester,
      TimeRecordTimeline(
        events: [
          event('08:00', RegistrationBoundary.start, faked: true),
          event('12:00', RegistrationBoundary.finish),
          event('13:00', RegistrationBoundary.start, faked: true),
        ],
      ),
    );

    expect(find.text('Started · Automatic'), findsOneWidget);
    expect(find.text(_faked), findsNWidgets(2));
  });
}
