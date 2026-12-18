import 'package:jitan_api/src/activities/activity_repository.dart';
import 'package:jitan_api/src/time_records/day_projects.dart';
import 'package:jitan_api/src/time_registration/workplace_clock.dart';
import 'package:test/test.dart';

void main() {
  final clock = WorkplaceClock('Europe/Brussels');
  ActivityRow row(int id, String type, DateTime at, int? address) => (id: id, typeName: type, at: at, addressId: address);
  const work = '${ActivityRepository.typePrefix}Work';
  const names = {100: 'Cooling towers', 200: 'Roof repairs'};

  test('the project of the day’s most recent activity; travel says nothing about it', () {
    final latest = DayProjects.latestOf({
      1: [
        row(1, work, DateTime.utc(2026, 10, 21, 6), 100),
        row(2, work, DateTime.utc(2026, 10, 21, 9), 200),
        row(3, ActivityRepository.transportType, DateTime.utc(2026, 10, 21, 12), 100),
      ],
    }, names, clock);

    expect(latest, {(1, DateTime.utc(2026, 10, 21)): 'Roof repairs'});
  });

  test('stopping work on a project leaves the day without one', () {
    final latest = DayProjects.latestOf({
      1: [row(1, work, DateTime.utc(2026, 10, 21, 6), 100), row(2, work, DateTime.utc(2026, 10, 21, 9), null)],
    }, names, clock);

    expect(latest, isEmpty);
  });

  test('days go by the workplace’s date: 23:30 UTC in October is the next day in Brussels', () {
    final latest = DayProjects.latestOf({
      1: [row(1, work, DateTime.utc(2026, 10, 21, 23, 30), 100)],
    }, names, clock);

    expect(latest.keys, [(1, DateTime.utc(2026, 10, 22))]);
  });
}
