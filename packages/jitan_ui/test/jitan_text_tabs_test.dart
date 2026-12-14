import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jitan_ui/jitan_ui.dart';

void main() {
  testWidgets('the chosen tab is dark with a line under its words; another one answers a tap', (tester) async {
    String? picked;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: JitanTextTabs<String>(
              options: const [('all', 'All'), ('active', 'Active')],
              value: 'all',
              counts: const {'all': 11, 'active': 10},
              onChanged: (value) => picked = value,
            ),
          ),
        ),
      ),
    );

    Color line(String label) =>
        (tester
                    .widget<DecoratedBox>(
                      find.ancestor(of: find.text(label), matching: find.byType(DecoratedBox)).first,
                    )
                    .decoration
                as BoxDecoration)
            .border!
            .bottom
            .color;
    expect(line('All'), JitanColors.ink);
    expect(line('Active'), Colors.transparent);
    expect(tester.widget<Text>(find.text('All')).style!.color, JitanColors.ink);
    expect(tester.widget<Text>(find.text('Active')).style!.color, JitanColors.inkMuted);
    expect(find.text('11'), findsOneWidget);
    expect(find.text('10'), findsOneWidget);
    expect(tester.getSize(find.byType(JitanTextTabs<String>)).height, 40);

    await tester.tap(find.text('All'));
    expect(picked, isNull, reason: 'already chosen');
    await tester.tap(find.text('Active'));
    expect(picked, 'active');
  });
}
