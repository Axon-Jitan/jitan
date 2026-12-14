import 'package:admin_web/src/period/chosen_period.dart';
import 'package:admin_web/src/period/period_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jitan_core/jitan_core.dart';
import 'package:jitan_ui/jitan_ui.dart';

void main() {
  final today = DateTime(2026, 12, 14);

  Widget button({required bool expanded, required double width}) => TranslationScope(
    translations: Translations(languageCode: 'en'),
    child: MaterialApp(
      home: Scaffold(
        body: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: width,
            child: Align(
              alignment: Alignment.topLeft,
              child: PeriodButton(
                period: ChosenPeriod.of(PeriodPreset.last7Days, today),
                today: today,
                onChanged: (_) {},
                expanded: expanded,
              ),
            ),
          ),
        ),
      ),
    ),
  );

  testWidgets('full width, on a phone: the texts start at the left and the chevron stands at the right edge', (
    tester,
  ) async {
    await tester.pumpWidget(button(expanded: true, width: 358));

    final whole = tester.getRect(find.byType(PeriodButton));
    expect(whole.width, 358);
    expect(tester.getRect(find.byIcon(Icons.keyboard_arrow_down)).right, whole.right - 10);
    expect(tester.getRect(find.text('Last 7 days')).left, whole.left + 14);
    expect(find.text('8 – 14 Dec 2026'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('beside other things it is only as wide as its texts', (tester) async {
    await tester.pumpWidget(button(expanded: false, width: 800));

    final whole = tester.getRect(find.byType(PeriodButton));
    expect(whole.width, lessThan(800));
    expect(tester.getRect(find.byIcon(Icons.keyboard_arrow_down)).right, whole.right - 10);
  });
}
