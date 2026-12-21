import 'package:jitan_api/src/activities/activity_minutes.dart';
import 'package:jitan_api/src/time_records/my_day_service.dart';
import 'package:jitan_api/src/time_records/week_plans.dart';
import 'package:jitan_api/src/time_registration/workplace_clock.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:test/test.dart';

// The break only off a day of more than 4 hours (D13a, product owner 2026-12-21).
// November in Brussels is UTC+1.
final _clock = WorkplaceClock('Europe/Brussels');
DateTime _at(String hhmm) => _clock.utcOf(DateTime(2026, 11, 11, int.parse(hhmm.substring(0, 2)), int.parse(hhmm.substring(3))));

const DayPlan _plan = (
  start: '08:00',
  finish: '16:30',
  breakStart: '12:00',
  breakFinish: '12:30',
  breakMinutes: 30,
  startMargin: 5,
  finishMargin: 5,
);

TimeRecordTime _time(int id, String hhmm) => TimeRecordTime(
  actualId: id,
  actual: _at(hhmm),
  rounded: _at(hhmm),
  method: TimeRecordMethod.manual,
  enteredByHand: false,
  actualLocal: hhmm,
  roundedLocal: hhmm,
);

TimeRecordDay _day(String start, [String? finish, int transport = 0]) => TimeRecordDay(
  employeeId: 1,
  employeeCode: 'KDV',
  date: DateTime.utc(2026, 11, 11),
  status: finish == null ? TimeRecordStatus.working : TimeRecordStatus.complete,
  start: _time(1, start),
  finish: finish == null ? null : _time(2, finish),
  transportMinutes: transport,
);

void main() {
  test('BreakRule: more than 4 hours, not 4 hours exactly', () {
    expect(BreakRule.applies(4 * 60), isFalse);
    expect(BreakRule.applies(4 * 60 + 1), isTrue);
  });

  group('the finished day', () {
    test('a short day keeps every minute, even over the break time', () {
      expect(MyDayService.registeredMinutes(_day('11:30', '12:00'), 30), 30, reason: 'the day Kevin finished at 12:14');
      expect(MyDayService.registeredMinutes(_day('09:00', '13:00'), 30), 4 * 60, reason: '4 hours exactly');
    });

    test('a day of more than 4 hours loses the whole break', () {
      expect(MyDayService.registeredMinutes(_day('08:00', '12:15'), 30), 4 * 60 + 15 - 30);
      expect(MyDayService.registeredMinutes(_day('08:00', '16:30'), 30), 8 * 60);
    });

    test('travel is not part of the 4 hours', () {
      expect(MyDayService.registeredMinutes(_day('08:00', '12:30', 60), 30), 4 * 60 + 30 - 60, reason: '3h 30m worked: no break');
    });
  });

  group('while the day runs', () {
    int? soFar(String start, String now) => MyDayService.workedSoFar(_day(start), _plan, _at(now), _clock);

    test('a day not yet over 4 hours counts through the break', () {
      expect(soFar('09:00', '12:20'), 3 * 60 + 20);
    });

    test('once over 4 hours, the part of the break passed comes off', () {
      expect(soFar('08:00', '12:10'), 4 * 60);
      expect(soFar('09:00', '13:30'), 4 * 60 + 30 - 30);
    });
  });

  test('the split leaves out the same: nothing on a short day, the break on a long one', () {
    const breakTime = [(12 * 60, 12 * 60 + 30)];
    expect(ActivityMinutes.leftOut(_clock, _day('11:30'), breakTime, _at('11:30'), _at('12:30')), isEmpty);
    expect(ActivityMinutes.leftOut(_clock, _day('08:00'), breakTime, _at('08:00'), _at('12:30')), breakTime);
  });
}
