import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jitan_ui/jitan_ui.dart';

void main() {
  Widget pills({Map<String, int>? counts, double? height}) => MaterialApp(
    home: Scaffold(
      body: Align(
        alignment: Alignment.topLeft,
        child: JitanPillSwitch<String>(
          options: const [('all', 'All'), ('active', 'Active')],
          value: 'all',
          counts: counts,
          height: height,
          onChanged: (_) {},
        ),
      ),
    ),
  );

  testWidgets('the chosen pill is white under its shadow, not a grey box', (tester) async {
    await tester.pumpWidget(pills());

    final chosen = tester
        .widgetList<Container>(find.ancestor(of: find.text('All'), matching: find.byType(Container)))
        .map((box) => box.decoration)
        .whereType<BoxDecoration>()
        .single;
    expect(chosen.color, JitanColors.surface);
    expect(chosen.boxShadow, isNotEmpty);
  });

  testWidgets('counts stand after the labels, and a height makes the track that tall', (tester) async {
    await tester.pumpWidget(pills(counts: const {'all': 11, 'active': 10}, height: 40));

    expect(find.text('11'), findsOneWidget);
    expect(find.text('10'), findsOneWidget);
    expect(tester.getSize(find.byType(JitanPillSwitch<String>)).height, 40);
    expect(tester.getRect(find.text('11')).left, greaterThan(tester.getRect(find.text('All')).right));
  });

  testWidgets('without counts or a height it is as it was', (tester) async {
    await tester.pumpWidget(pills());
    expect(find.text('11'), findsNothing);
    expect(tester.getSize(find.byType(JitanPillSwitch<String>)).height, lessThan(40));
  });
}
