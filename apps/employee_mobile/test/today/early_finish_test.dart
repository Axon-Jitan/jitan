import 'package:employee_mobile/src/home/early_finish.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jitan_models/jitan_models.dart';

/// When Finish asks first (product owner, 2026-12-21; Figma 1903:79).
void main() {
  MyDay day(String? finish) => MyDay(date: DateTime.utc(2026, 10, 22), firstDay: false, scheduledStart: '08:00', scheduledFinish: finish);

  test('more than 30 minutes before the planned finish asks', () {
    expect(EarlyFinish.asks(day('16:30'), DateTime(2026, 10, 22, 12, 14)), isTrue);
    expect(EarlyFinish.asks(day('16:30'), DateTime(2026, 10, 22, 15, 59)), isTrue);
  });

  test('from 30 minutes before the planned finish on, one tap', () {
    expect(EarlyFinish.asks(day('16:30'), DateTime(2026, 10, 22, 16)), isFalse);
    expect(EarlyFinish.asks(day('16:30'), DateTime(2026, 10, 22, 18, 5)), isFalse);
  });

  test('a day with nothing planned asks', () {
    expect(EarlyFinish.asks(day(null), DateTime(2026, 10, 22, 17)), isTrue);
  });
}
