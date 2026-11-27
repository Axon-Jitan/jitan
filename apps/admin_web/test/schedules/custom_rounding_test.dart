import 'package:admin_web/src/schedules/schedule_form_fields.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jitan_core/jitan_core.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

void main() {
  for (final width in [390.0, 1440.0]) {
    testWidgets('custom direction and minutes at $width', (tester) async {
      tester.view.physicalSize = Size(width, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      ScheduleRounding? value;
      await tester.pumpWidget(TranslationScope(translations: Translations.english(), child: MaterialApp(theme: JitanTheme.web(),
        home: Scaffold(body: StatefulBuilder(builder: (context, setState) => JitanSettingsCard(rows: [
          JitanSettingsRow(label: 'Start rounding', value: ScheduleRoundingSelect(value: value,
            intervals: [for (var i=1; i<=1440; i++) i], onChanged: (v) => setState(() => value=v))),
        ]))),
      )));
      await tester.tap(find.text('No rounding')); await tester.pumpAndSettle();
      await tester.tap(find.text('Up').last); await tester.pumpAndSettle();
      expect(value!.roundUp, isTrue);
      expect(value!.intervalMinutes, 0, reason:'do not silently choose an interval');
      await tester.enterText(find.byType(TextField), '90'); await tester.pump();
      expect(value!.intervalMinutes,90);
      await tester.tap(find.text('Up')); await tester.pumpAndSettle();
      await tester.tap(find.text('Down').last); await tester.pumpAndSettle();
      expect((value!.roundUp,value!.intervalMinutes),(false,90));
      await tester.enterText(find.byType(TextField),'7'); await tester.pump();
      expect(value!.intervalMinutes,7);
      await tester.enterText(find.byType(TextField),'0'); await tester.pump();
      expect(find.textContaining('whole minutes'),findsOneWidget);
      await tester.tap(find.text('Down')); await tester.pumpAndSettle();
      await tester.tap(find.text('No rounding').last); await tester.pumpAndSettle();
      expect(value,isNull); expect(find.byType(TextField),findsNothing);
      expect(tester.takeException(),isNull);
    });
  }
}
