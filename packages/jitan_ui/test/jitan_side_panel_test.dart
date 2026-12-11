import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jitan_ui/jitan_ui.dart';

void main() {
  Future<void> open(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => showJitanSidePanel<void>(
              context,
              builder: (context) => JitanSidePanel(
                title: 'Almeco office',
                subtitle: 'Active',
                onClose: () => Navigator.of(context).pop(),
                body: const Text('Fields'),
                actions: const [Text('Save')],
              ),
            ),
            child: const Text('Open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
  }

  testWidgets('slides in at the right edge, full height, 560 wide; the ✕ closes it', (tester) async {
    await open(tester, const Size(1440, 900));

    final panel = tester.getRect(find.byType(JitanSidePanel));
    expect((panel.right, panel.width, panel.height), (1440.0, JitanSidePanel.width, 900.0));
    expect(find.text('Fields'), findsOneWidget);
    expect(find.text('Save'), findsOneWidget);

    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(find.byType(JitanSidePanel), findsNothing);
  });

  testWidgets('the whole width on a phone; Escape closes it', (tester) async {
    await open(tester, const Size(390, 844));

    expect(tester.getRect(find.byType(JitanSidePanel)).width, 390);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byType(JitanSidePanel), findsNothing);
  });
}
