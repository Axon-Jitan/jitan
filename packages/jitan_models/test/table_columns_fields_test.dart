import 'package:jitan_models/jitan_models.dart';
import 'package:test/test.dart';

/// What HR may add as columns (Figma `1807:2`, `1807:1713`) survives the wire.
void main() {
  test('a time-record day keeps its planned minutes, late and early minutes, project and groups', () {
    final day = TimeRecordDay.fromJson(
      TimeRecordDay(
        employeeId: 1,
        employeeCode: 'SBW',
        date: DateTime.utc(2026, 12, 18),
        status: TimeRecordStatus.complete,
        plannedMinutes: 480,
        lateMinutes: 12,
        leftEarlyMinutes: 20,
        projectName: 'Cooling towers',
        groups: const ['Blue collar'],
      ).toJson(),
    );

    expect((day.plannedMinutes, day.lateMinutes, day.leftEarlyMinutes, day.projectName), (480, 12, 20, 'Cooling towers'));
    expect(day.groups, ['Blue collar']);
  });

  test('a day without them stays without them', () {
    final json = TimeRecordDay(employeeId: 1, employeeCode: 'SBW', date: DateTime.utc(2026, 12, 18), status: TimeRecordStatus.working).toJson();

    expect(json.keys, isNot(anyOf(contains('plannedMinutes'), contains('lateMinutes'), contains('projectName'), contains('groups'))));
    expect(TimeRecordDay.fromJson(json).groups, isEmpty);
  });

  test('a report row keeps its days late, time away, companies and groups', () {
    final row = HoursReportEmployee.fromJson(
      const HoursReportEmployee(
        employeeId: 1,
        code: 'SBW',
        plannedMinutes: 960,
        registeredMinutes: 900,
        daysToReview: 0,
        days: [],
        daysLate: 2,
        awayMinutes: 45,
        companyIds: [7],
        groups: ['White collar'],
      ).toJson(),
    );

    expect((row.daysLate, row.awayMinutes), (2, 45));
    expect(row.companyIds, [7]);
    expect(row.groups, ['White collar']);
  });
}
