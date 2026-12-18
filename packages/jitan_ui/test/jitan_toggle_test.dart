import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jitan_ui/jitan_ui.dart';

void main() {
  Future<List<bool>> pump(WidgetTester tester, {required bool value, bool fixed = false}) async {
    final changes = <bool>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: JitanToggle(value: value, semanticLabel: 'Recent changes', onChanged: fixed ? null : changes.add),
          ),
        ),
      ),
    );
    return changes;
  }

  Color track(WidgetTester tester) =>
      (tester.widget<AnimatedContainer>(find.byType(AnimatedContainer)).decoration! as ShapeDecoration).color!;

  testWidgets('36 × 20; a tap asks for the other state', (tester) async {
    final changes = await pump(tester, value: true);

    expect(tester.getSize(find.byType(AnimatedContainer)), const Size(36, 20));
    expect(track(tester), JitanColors.ink);
    await tester.tap(find.byType(JitanToggle));
    expect(changes, [false]);
  });

  testWidgets('off is a faint track; the keyboard switches it too', (tester) async {
    final changes = await pump(tester, value: false);

    expect(track(tester), JitanColors.ink.withValues(alpha: 0.14));
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(changes, [true]);
  });

  testWidgets('fixed: greyed, and a tap changes nothing; screen readers hear its state', (tester) async {
    final handle = tester.ensureSemantics();
    final changes = await pump(tester, value: true, fixed: true);

    expect(track(tester), JitanColors.ink.withValues(alpha: 0.35));
    await tester.tap(find.byType(JitanToggle), warnIfMissed: false);
    expect(changes, isEmpty);
    expect(
      tester.getSemantics(find.byType(JitanToggle)),
      matchesSemantics(label: 'Recent changes', hasToggledState: true, isToggled: true, hasEnabledState: true),
    );
    handle.dispose();
  });
}
