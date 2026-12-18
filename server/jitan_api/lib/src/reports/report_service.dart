import 'package:jitan_models/jitan_models.dart';

import '../activities/trip_kilometres.dart';
import '../companies/company_repository.dart';
import '../employees/employee_repository.dart';
import '../http/api_exception.dart';
import 'report_period.dart';
import '../time_records/day_attendances.dart';
import '../time_records/my_day_service.dart';
import '../time_records/time_record_service.dart';
import '../time_records/week_plans.dart';
import '../time_registration/workplace_clock.dart';

/// The hours report (Figma `1467:2`, D24), for any period: calculated when opened,
/// never stored, from the same days as Time records. It holds only what
/// Jitan can calculate; overtime and absence have no rule or data yet.
class ReportService {
  ReportService({
    required this._days,
    required this._plans,
    required this._employees,
    required this._companies,
    required this._clock,
    this._kilometres,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final TimeRecordService _days;
  final WeekPlans _plans;
  final EmployeeRepository _employees;
  final CompanyRepository _companies;
  final WorkplaceClock _clock;

  /// `null` on a database without the proposed tables.
  final TripKilometres? _kilometres;
  final DateTime Function() _now;

  static const _toReview = {
    TimeRecordStatus.missingStart,
    TimeRecordStatus.missingFinish,
    TimeRecordStatus.pendingReview,
    TimeRecordStatus.noRegistration,
  };

  /// The period [from]–[to] (`yyyy-MM-dd`, both included) for the employees
  /// of [companyId], or of every company for which [mayView] is true. An
  /// employee in several companies shows with all their hours: registrations
  /// have no company yet (GAP-03).
  ///
  /// 400 for a missing, malformed, reversed or too long period; 404 for an
  /// unknown company.
  Future<HoursReport> hours({
    required String? from,
    required String? to,
    required Future<bool> Function(int companyId) mayView,
    int? companyId,
  }) async {
    final (:first, :last) = ReportPeriod.parse(from, to);

    final List<int> companyIds;
    if (companyId != null) {
      if (!await _companies.exists(companyId)) throw ApiException.notFound('Company $companyId does not exist.');
      companyIds = [companyId];
    } else {
      companyIds = [
        for (final company in await _companies.listCompanies())
          if (await mayView(company.id)) company.id,
      ];
    }

    final employees = await _employees.listForCompanies(companyIds);
    final days = await _days.daysOf(employees, first, last);
    final plans = await _plans.of([for (final e in employees) e.id]);
    final everRegistered = await _days.everRegistered([for (final e in employees) e.id]);
    final trips = await _kilometres?.listOfUsers(
      [for (final e in employees) e.id],
      _clock.utcOf(DateTime(first.year, first.month, first.day)),
      _clock.utcOf(DateTime(last.year, last.month, last.day + 1)),
    );
    final local = _clock.wallClockOf(_now().toUtc());
    final today = DateTime.utc(local.year, local.month, local.day);
    final end = last.isBefore(today) ? last : today;

    final rows = <HoursReportEmployee>[];
    for (final employee in employees) {
      final week = plans[employee.id] ?? const {};
      final byDate = {for (final d in days) if (d.employeeId == employee.id) d.date: d};
      var planned = 0, registered = 0, travel = 0, toReview = 0, late = 0, away = 0;
      final reportDays = <HoursReportDay>[];
      for (var date = first; !date.isAfter(end); date = DateTime.utc(date.year, date.month, date.day + 1)) {
        final plan = week[date.weekday];
        final day = byDate[date];
        if (day?.status != TimeRecordStatus.nonWork) planned += WeekPlans.plannedMinutes(plan) ?? 0;
        if (day == null) continue;
        // A day still running counts so far; planned counts the whole day.
        final minutes = MyDayService.registeredMinutes(day, plan?.breakMinutes ?? 0) ??
            MyDayService.workedSoFar(day, plan, _now().toUtc(), _clock);
        registered += minutes ?? 0;
        travel += day.transportMinutes;
        away += day.awayMinutes;
        if (DayAttendances.of(day, plan, _clock) == DayAttendance.late) late++;
        if (_toReview.contains(day.status)) toReview++;
        reportDays.add(
          HoursReportDay(
            date: date,
            status: day.status,
            start: day.start?.roundedLocal ?? day.start?.actualLocal,
            finish: day.finish?.roundedLocal ?? day.finish?.actualLocal,
            registeredMinutes: minutes,
            awayMinutes: day.awayMinutes,
          ),
        );
      }
      if (planned == 0 && reportDays.isEmpty) continue;
      final travelled = trips?[employee.id] ?? const <ReportTrip>[];
      rows.add(
        HoursReportEmployee(
          employeeId: employee.id,
          firstName: employee.firstName,
          lastName: employee.lastName,
          code: employee.code,
          plannedMinutes: planned,
          registeredMinutes: registered,
          daysToReview: toReview,
          days: reportDays.reversed.toList(),
          trips: travelled.length,
          distanceMetres: travelled.fold(0, (total, trip) => total + (trip.metres ?? 0)),
          tripsWithoutDistance: travelled.where((trip) => trip.metres == null).length,
          tripList: travelled.reversed.toList(),
          travelMinutes: travel,
          everRegistered: everRegistered.contains(employee.id),
          daysLate: late,
          awayMinutes: away,
          companyIds: employee.companyIds,
          groups: employee.groups,
        ),
      );
    }
    return HoursReport(from: first, to: last, employees: rows);
  }
}
