import 'package:admin_web/src/schedules/schedule_form_fields.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jitan_core/jitan_core.dart';
import 'package:jitan_ui/jitan_ui.dart';

void main() {
  testWidgets('time typing, validation, suggestions and keyboard dismissal', (tester) async {
    String? value;
    await tester.pumpWidget(TranslationScope(translations: Translations.english(), child: MaterialApp(theme: JitanTheme.web(),
      home: Scaffold(body: StatefulBuilder(builder: (context, setState) => Center(child: ScheduleTimeField(chip: true,
        value: value, onChanged: (v) => setState(() => value = v), semanticLabel: 'Start time')))),
    )));
    await tester.enterText(find.byType(TextField), '830');
    await tester.testTextInput.receiveAction(TextInputAction.next);
    await tester.pumpAndSettle();
    expect(value, '08:30');
    await tester.enterText(find.byType(TextField), '1737');
    expect(value, '17:37');
    await tester.enterText(find.byType(TextField), '2560');
    await tester.testTextInput.receiveAction(TextInputAction.next);
    await tester.pumpAndSettle();
    expect(find.text('Use 00:00-23:59'), findsOneWidget);
    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, '2560');
    await tester.tap(find.byType(PopupMenuButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('08:15').last);
    await tester.pumpAndSettle();
    expect(value, '08:15');
    await tester.tap(find.byType(PopupMenuButton<String>));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(value, '08:15');
    expect(tester.takeException(), isNull);
  });
}
