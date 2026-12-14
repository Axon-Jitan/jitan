import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jitan_core/jitan_core.dart';
import 'package:jitan_ui/jitan_ui.dart';

Widget _grid({DateTime? from, DateTime? to, DateTime? previewTo, DateTime? today}) => TranslationScope(
  translations: Translations(languageCode: 'en'),
  child: MaterialApp(
    home: Scaffold(
      body: Center(
        child: SizedBox(
          width: 280,
          child: JitanMonthGrid(
            month: DateTime(2026, 11),
            from: from,
            to: to,
            previewTo: previewTo,
            today: today,
            onPick: (_) {},
          ),
        ),
      ),
    ),
  ),
);

/// Every painted box of [colour], with its size on screen.
List<(BoxDecoration, Size)> _boxes(WidgetTester tester, Color colour) => [
  for (final element in find.byType(Container).evaluate())
    if ((element.widget as Container).decoration case final BoxDecoration box when box.color == colour)
      (box, element.size!),
];

void main() {
  testWidgets('a period is two circles joined by one band, rounded where a week ends', (tester) async {
    // Tuesday 10 to Thursday 19 November 2026.
    await tester.pumpWidget(_grid(from: DateTime(2026, 11, 10), to: DateTime(2026, 11, 19)));

    final ends = _boxes(tester, JitanColors.vermilion);
    expect(ends, hasLength(2));
    for (final (box, size) in ends) {
      expect(box.shape, BoxShape.circle);
      expect(size, const Size(32, 32));
    }

    // Eight days between, and half a cell under each circle.
    final band = _boxes(tester, JitanColors.dateRange);
    expect(band, hasLength(10));
    expect(band.where((piece) => piece.$2.width == 20.5), hasLength(2));
    expect(band.every((piece) => piece.$2.height == 32), isTrue);
    const round = Radius.circular(16);
    final radii = [for (final (box, _) in band) box.borderRadius! as BorderRadius];
    expect(radii.where((radius) => radius.topRight == round), hasLength(1), reason: 'Sunday 15');
    expect(radii.where((radius) => radius.topLeft == round), hasLength(1), reason: 'Monday 16');
    expect(tester.takeException(), isNull);
  });

  testWidgets('an end at the edge of a week has no band sticking out', (tester) async {
    // Sunday 15 November to a day in the next month.
    await tester.pumpWidget(_grid(from: DateTime(2026, 11, 15), to: DateTime(2026, 12, 14)));

    final band = _boxes(tester, JitanColors.dateRange);
    expect(band, hasLength(15), reason: '16 to 30 November, nothing under the 15th');
    expect(band.every((piece) => piece.$2.width == 41), isTrue);
    final last = band.last.$1.borderRadius! as BorderRadius;
    expect(last.topRight, const Radius.circular(16), reason: 'the month ends on Monday 30');
    expect(last.topLeft, const Radius.circular(16));
  });

  testWidgets('one day has a circle and no band; today has a dot until it is chosen', (tester) async {
    await tester.pumpWidget(
      _grid(from: DateTime(2026, 11, 10), to: DateTime(2026, 11, 10), today: DateTime(2026, 11, 25)),
    );
    expect(_boxes(tester, JitanColors.dateRange), isEmpty);
    expect(_boxes(tester, JitanColors.vermilion).map((piece) => piece.$2), [const Size(32, 32), const Size(4, 4)]);

    await tester.pumpWidget(
      _grid(from: DateTime(2026, 11, 25), to: DateTime(2026, 11, 25), today: DateTime(2026, 11, 25)),
    );
    expect(_boxes(tester, JitanColors.vermilion).map((piece) => piece.$2), [const Size(32, 32)]);
  });

  testWidgets('the preview is the same band, lighter, ending round under the pointer', (tester) async {
    await tester.pumpWidget(_grid(from: DateTime(2026, 11, 10), previewTo: DateTime(2026, 11, 12)));

    final preview = _boxes(tester, JitanMonthGrid.previewColour);
    expect(preview, hasLength(3), reason: 'half under the 10th, the 11th and the 12th');
    expect((preview.last.$1.borderRadius! as BorderRadius).topRight, const Radius.circular(16));
    expect(_boxes(tester, JitanColors.dateRange), isEmpty);
  });

  testWidgets('weekdays have two letters, and a day that cannot be chosen stays readable', (tester) async {
    await tester.pumpWidget(
      TranslationScope(
        translations: Translations(languageCode: 'en'),
        child: MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 280,
              child: JitanMonthGrid(
                month: DateTime(2026, 11),
                from: null,
                to: null,
                latest: DateTime(2026, 11, 20),
                onPick: (_) {},
              ),
            ),
          ),
        ),
      ),
    );

    for (final name in ['Mo', 'Tu', 'We', 'Th', 'Fr', 'Sa', 'Su']) {
      expect(find.text(name), findsOneWidget);
    }
    expect(tester.widget<Text>(find.text('20')).style!.color, JitanColors.ink);
    expect(tester.widget<Text>(find.text('21')).style!.color, JitanColors.disabledText);
  });
}
