import 'dart:ui' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jitan_ui/jitan_ui.dart';

void main() {
  Future<void> open(WidgetTester tester) => tester.pumpWidget(MaterialApp(
    theme: JitanTheme.web(),
    home: const Scaffold(body: Center(child: JitanInfoIcon(message: 'Arrival help'))),
  ));

  for (final kind in [PointerDeviceKind.mouse, PointerDeviceKind.touch]) {
    testWidgets('$kind click shows help before the hover delay', (tester) async {
      await open(tester);
      expect(find.text('Arrival help'), findsNothing);
      await tester.tap(find.byType(IconButton), kind: kind);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1));
      expect(find.text('Arrival help'), findsOneWidget);
    });
  }

  testWidgets('keyboard activates the information button', (tester) async {
    await open(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1));
    expect(find.text('Arrival help'), findsOneWidget);
  });
}
