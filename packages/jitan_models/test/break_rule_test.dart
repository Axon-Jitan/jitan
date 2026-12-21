import 'package:jitan_models/jitan_models.dart';
import 'package:test/test.dart';

/// The break only off a day of more than 4 hours (D13a, product owner 2026-12-21).
void main() {
  TimeRecordTime time(int id, int hour, int minute) => TimeRecordTime(
    actualId: id,
    actual: DateTime.utc(2026, 11, 11, hour, minute),
    rounded: DateTime.utc(2026, 11, 11, hour, minute),
    method: TimeRecordMethod.manual,
    enteredByHand: false,
    actualLocal: '',
  );
  TimeRecordDay day(int fromHour, int toHour, {int away = 0, int transport = 0}) => TimeRecordDay(
    employeeId: 1,
    employeeCode: 'KDV',
    date: DateTime.utc(2026, 11, 11),
    status: TimeRecordStatus.complete,
    start: time(1, fromHour, 0),
    finish: time(2, toHour, 0),
    awayMinutes: away,
    transportMinutes: transport,
  );

  test('a finished day of more than 4 hours lost its break; 4 hours exactly did not', () {
    expect(BreakRule.takenOff(day(8, 13)), isTrue);
    expect(BreakRule.takenOff(day(8, 12)), isFalse);
  });

  test('travel does not count, and time away replaces the break', () {
    expect(BreakRule.takenOff(day(8, 13, transport: 90)), isFalse);
    expect(BreakRule.takenOff(day(8, 17, away: 30)), isFalse);
  });

  test('a day not finished has lost nothing yet', () {
    expect(BreakRule.takenOff(null), isFalse);
  });
}
