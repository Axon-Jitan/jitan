import 'package:employee_mobile/src/home/home_clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

ClockFacePainter _painter(WidgetTester tester) => tester
    .widget<CustomPaint>(find.descendant(of: find.byType(HomeClock), matching: find.byType(CustomPaint)))
    .painter! as ClockFacePainter;

Widget _clock(DateTime now, {bool still = false}) => MediaQuery(
  data: MediaQueryData(disableAnimations: still),
  child: Directionality(textDirection: TextDirection.ltr, child: Center(child: HomeClock(now: now))),
);

void main() {
  testWidgets('Home\'s clock has a seconds hand that moves each second (product owner, 2026-12-21)', (tester) async {
    await tester.pumpWidget(_clock(DateTime(2026, 12, 21, 10, 19, 25)));
    final first = _painter(tester).second;
    expect(first, isNotNull);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 1100)));
    await tester.pump(const Duration(seconds: 1));
    expect(_painter(tester).second, isNot(first));
    expect(_painter(tester).hour, 10);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('with less motion asked for, the clock keeps still: no seconds hand', (tester) async {
    await tester.pumpWidget(_clock(DateTime(2026, 12, 21, 10, 19, 25), still: true));
    expect(_painter(tester).second, isNull);
    expect(_painter(tester).minute, 19);
  });

  test('the other clocks (Period, a time entry) have no seconds hand', () {
    expect(ClockFacePainter(hour: 10, minute: 19).second, isNull);
  });
}
