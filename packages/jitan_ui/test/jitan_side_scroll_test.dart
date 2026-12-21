import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jitan_ui/jitan_ui.dart';

void main() {
  Widget table(JitanSideScrollController side, double width) => MaterialApp(
    home: Scaffold(
      body: Center(
        child: SizedBox(
          width: width,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(height: 40, child: JitanSideScrollGestures(
                controller: side,
                child: JitanSideScrollRow(
                  controller: side,
                  flexes: const [2, 1, 1, 1, 1],
                  minWidths: const [200, 150, 150, 150, 150],
                  cells: [for (final name in ['Name', 'A', 'B', 'C', 'D']) Text(name)],
                ),
              )),
              JitanSideScrollBar(controller: side),
            ],
          ),
        ),
      ),
    ),
  );

  testWidgets('columns that fit share the width and nothing slides', (tester) async {
    final side = JitanSideScrollController();
    addTearDown(side.dispose);
    tester.view.physicalSize = const Size(1400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(table(side, 1200));
    await tester.pump();
    expect(side.scrolls, isFalse);
    expect(tester.getSize(find.ancestor(of: find.text('Name'), matching: find.byType(Expanded)).first).width, closeTo(400, 1));
  });

  testWidgets('columns that do not fit slide, the first stays in place', (tester) async {
    final side = JitanSideScrollController();
    addTearDown(side.dispose);
    await tester.pumpWidget(table(side, 500));
    await tester.pump();
    expect(side.scrolls, isTrue);
    expect(side.content, 600);
    expect(side.visible, 300);

    final nameAt = tester.getTopLeft(find.text('Name')).dx;
    final aAt = tester.getTopLeft(find.text('A')).dx;

    // A sideways swipe on a trackpad, or the wheel with Shift.
    final pointer = TestPointer(1, PointerDeviceKind.mouse);
    await tester.sendEventToBinding(pointer.hover(tester.getCenter(find.text('B'))));
    await tester.sendEventToBinding(pointer.scroll(const Offset(120, 0)));
    await tester.pump();
    expect(side.offset, 120);
    expect(tester.getTopLeft(find.text('Name')).dx, nameAt);
    expect(tester.getTopLeft(find.text('A')).dx, aAt - 120);

    // A drag, never past the end.
    await tester.drag(find.byType(JitanSideScrollRow), const Offset(-1000, 0));
    await tester.pump();
    expect(side.offset, side.maxOffset);
    await tester.pump(JitanSideScrollController.barLingers);
  });

  testWidgets('the bar shows only under the pointer or while sliding, then fades out (2026-12-21)', (tester) async {
    final side = JitanSideScrollController();
    addTearDown(side.dispose);
    await tester.pumpWidget(table(side, 500));
    await tester.pump();
    double shown() => tester.widget<AnimatedOpacity>(find.descendant(of: find.byType(JitanSideScrollBar), matching: find.byType(AnimatedOpacity))).opacity;
    expect(side.scrolls, isTrue);
    expect(shown(), 0, reason: 'the fade at the edge already says there is more');

    final pointer = TestPointer(1, PointerDeviceKind.mouse);
    await tester.sendEventToBinding(pointer.hover(tester.getCenter(find.text('B'))));
    await tester.pump();
    expect(shown(), 1, reason: 'over the table');

    await tester.sendEventToBinding(pointer.hover(const Offset(1, 1)));
    await tester.pump();
    expect(shown(), 0, reason: 'the pointer left');

    side.scrollBy(80);
    await tester.pump();
    expect(shown(), 1, reason: 'while sliding');
    await tester.pump(JitanSideScrollController.barLingers);
    expect(shown(), 0, reason: 'a moment after it stopped');
  });
}
