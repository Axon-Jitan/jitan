import 'package:jitan_models/jitan_models.dart';

import '../activities/activity_entries.dart';
import '../activities/activity_minutes.dart';
import '../activities/activity_repository.dart';
import '../activities/activity_split.dart';
import '../activities/trip_kilometres.dart';
import '../companies/company_repository.dart';
import '../employees/employee_repository.dart';
import '../http/api_exception.dart';
import '../schedules/schedule_names.dart';
import '../schedules/schedule_repository.dart';
import '../time_registration/registration_rounding.dart';
import '../time_registration/time_reg_type_names.dart';
import '../time_registration/rounding/rounding_calculator.dart';
import '../time_registration/rounding/rounding_policy.dart';
import '../time_registration/workplace_clock.dart';
import 'day_projects.dart';
import 'time_record_days.dart';
import 'day_attendances.dart';
import 'my_day_service.dart';
import 'time_record_repository.dart';
import 'week_plans.dart';

/// HR/Admin Time records (phase 3, slice 2; Figma `160:2`): the employees'
/// working days in a period, each with its actual and rounded start and
/// finish and a calculated status.
class TimeRecordService {
  TimeRecordService({
    required this._records,
    required this._employees,
    required this._companies,
    required this._clock,
    required this._schedules,
    required this._rounding,
    this._kilometres,
    this._projects,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final TimeRecordRepository _records;
  final EmployeeRepository _employees;
  final CompanyRepository _companies;
  final WorkplaceClock _clock;
  final ScheduleRepository _schedules;
  final RegistrationRounding _rounding;

  /// Trip distances (D23); `null` on a database without the proposed tables.
  final TripKilometres? _kilometres;

  /// The employees' activities (D44), for each day's most recent project and
  /// how its time splits; `null` leaves both out.
  final DayActivitiesOf? _projects;

  final DateTime Function() _now;

  /// The registration types of an automatic start or finish: only they can
  /// say "Location may be faked".
  static final _automatic = {
    for (final boundary in RegistrationBoundary.values) TimeRegTypeNames.actual(boundary, TimeRegistrationMethod.geofence),
  };

  static final _date = RegExp(r'^\d{4}-\d{2}-\d{2}$');

  /// Days from [from] to [to] (workplace-local dates `yyyy-MM-dd`, both
  /// inclusive, at most [TimeRecordList.maxPeriodDays]) of the employees of
  /// [companyId], or of every company for which [mayView] is true, filtered
  /// by name or code with [search].
  ///
  /// 400 for a missing or malformed date, a reversed or too long period, or
  /// a search longer than [EmployeeService.maxSearchLength]-like limit; 404
  /// for an unknown company.
  Future<TimeRecordList> records({
    int? companyId,
    String? search,
    required String? from,
    required String? to,
    required Future<bool> Function(int companyId) mayView,
  }) async {
    final first = _parseDate(from, 'from');
    final last = _parseDate(to, 'to');
    if (last.isBefore(first)) throw const ApiException.validation('to', 'The period ends before it starts.');
    if (last.difference(first).inDays + 1 > TimeRecordList.maxPeriodDays) {
      throw const ApiException.validation('to', 'A period can be at most ${TimeRecordList.maxPeriodDays} days.');
    }
    final term = search?.trim() ?? '';
    if (term.length > 100) throw const ApiException.badRequest('Search text must be at most 100 characters.');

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

    final employees = await _employees.listForCompanies(companyIds, nameOrCodeContains: term.isEmpty ? null : term);
    return TimeRecordList(days: await _forHr(employees, await daysOf(employees, first, last), first, last));
  }

  /// What only HR's list has, as the Dashboard counts it: each finished day's
  /// attendance against the schedule (D11b), and today's scheduled employees
  /// without any registration yet, as "Not started".
  Future<List<TimeRecordDay>> _forHr(List<EmployeeSummary> employees, List<TimeRecordDay> days, DateTime first, DateTime last) async {
    final plans = await WeekPlans(_schedules).of([for (final e in employees) e.id]);
    final local = _clock.wallClockOf(_now().toUtc());
    final today = DateTime.utc(local.year, local.month, local.day);
    final groups = {for (final e in employees) e.id: e.groups};
    final found = await _projects?.call(
      [for (final e in employees) e.id],
      _clock.utcOf(DateTime(first.year, first.month, first.day)),
      _clock.utcOf(DateTime(last.year, last.month, last.day + 1)),
    );
    final projects = found == null ? const <(int, DateTime), String>{} : DayProjects.latestOf(found.rows, found.names, _clock);
    final activities = found == null ? const <(int, DateTime), List<ActivityRow>>{} : DayProjects.byDay(found.rows, _clock);
    final now = _now().toUtc();
    final result = [
      for (final day in days)
        _withPlan(
          day,
          plans[day.employeeId]?[day.date.weekday],
          project: projects[(day.employeeId, day.date)],
          groups: groups[day.employeeId] ?? const [],
          breakdown: _split(
            day,
            plans[day.employeeId]?[day.date.weekday],
            activities[(day.employeeId, day.date)],
            found?.names ?? const {},
            now,
            isToday: day.date == today,
          ),
        ),
    ];
    if (today.isBefore(first) || today.isAfter(last)) return result;
    final hasToday = {
      for (final day in days)
        if (day.date == today) day.employeeId,
    };
    for (final employee in employees) {
      if (!employee.isActive || hasToday.contains(employee.id)) continue;
      if (WeekPlans.plannedMinutes(plans[employee.id]?[today.weekday]) == null) continue;
      result.add(
        TimeRecordDay(
          employeeId: employee.id,
          firstName: employee.firstName,
          lastName: employee.lastName,
          employeeCode: employee.code,
          date: today,
          status: TimeRecordStatus.notStarted,
          companyIds: employee.companyIds,
          plannedStart: plans[employee.id]?[today.weekday]?.start,
          plannedFinish: plans[employee.id]?[today.weekday]?.finish,
          plannedMinutes: WeekPlans.plannedMinutes(plans[employee.id]?[today.weekday]),
          groups: employee.groups,
        ),
      );
    }
    String name(TimeRecordDay d) => '${d.lastName ?? ''} ${d.firstName ?? ''} ${d.employeeCode}'.toLowerCase();
    return result..sort((a, b) {
      final byDate = b.date.compareTo(a.date);
      return byDate != 0 ? byDate : name(a).compareTo(name(b));
    });
  }

  /// [day] with its attendance against [plan], the plan's work hours, which
  /// HR sees beside a correction, and what the day counts as worked.
  /// [day] also gets by how much it was late or left early, the minutes its
  /// schedule plans (none on a day that isn't a work day), its most recent
  /// project from [projects] and the employee's [groups]: what HR may add as
  /// columns (Figma `1807:2`).
  TimeRecordDay _withPlan(
    TimeRecordDay day,
    DayPlan? plan, {
    String? project,
    List<String> groups = const [],
    ActivityBreakdown? breakdown,
  }) {
    final off = DayAttendances.minutes(day, plan, _clock);
    return day.copyWith(
      workedSoFarMinutes: MyDayService.workedSoFar(day, plan, _now().toUtc(), _clock),
      breakdown: breakdown,
      attendance: DayAttendances.of(day, plan, _clock),
      plannedStart: plan?.start,
      plannedFinish: plan?.finish,
      workedMinutes: MyDayService.registeredMinutes(day, plan?.breakMinutes ?? 0),
      plannedMinutes: day.status == TimeRecordStatus.nonWork ? null : WeekPlans.plannedMinutes(plan),
      lateMinutes: off.late,
      leftEarlyMinutes: off.leftEarly,
      projectName: project,
      groups: groups,
    );
  }

  /// How [day]'s time splits over [rows], its activities, as on the phone's
  /// Period (2026-12-21); `null` without activities or a window to count.
  ActivityBreakdown? _split(
    TimeRecordDay day,
    DayPlan? plan,
    List<ActivityRow>? rows,
    Map<int, String> names,
    DateTime now, {
    required bool isToday,
  }) {
    if (rows == null || rows.isEmpty) return null;
    final window = MyDayService.splitWindow(day, now, isToday: isToday);
    if (window == null) return null;
    final (:from, :until) = window;
    final split = ActivitySplit.of(
      _clock,
      rows,
      first: from,
      opened: day.start?.actual,
      last: until,
      left: ActivityMinutes.leftOut(_clock, day, ActivityMinutes.breakOf(plan), from, until),
      projectNames: names,
      kindOf: ActivityEntries.kindOf,
    );
    return ActivityBreakdown(
      clientMinutes: split.client,
      internalMinutes: split.internal,
      otherMinutes: split.other,
      transportMinutes: split.transport,
      trips: split.trips,
      projects: split.projects,
    );
  }

  /// Those of [userIds] who have ever registered anything.
  Future<Set<int>> everRegistered(List<int> userIds) async => (await _records.firstRegistrations(userIds)).keys.toSet();

  /// The days of [employees] from [first] to [last] (local dates), with each
  /// pending correction's rounded time.
  Future<List<TimeRecordDay>> daysOf(List<EmployeeSummary> employees, DateTime first, DateTime last) async {
    final ids = [for (final e in employees) e.id];
    final rows = await _records.registrationsOf(ids, _clock.utcOf(first), _clock.utcOf(last.add(const Duration(days: 1))));
    final local = _clock.wallClockOf(_now().toUtc());
    final days = TimeRecordDays.build(
      rows: rows,
      employees: {for (final e in employees) e.id: e},
      clock: _clock,
      today: DateTime.utc(local.year, local.month, local.day),
      scheduledWeekdays: await _workWeekdays(ids),
      firstRegistrations: await _records.firstRegistrations(ids),
      locationMayBeFaked: await _records.locationMayBeFaked([for (final r in rows) if (_automatic.contains(r.typeName)) r.id]),
      from: first,
      to: last,
    );
    return _withTrips([for (final day in days) day.pending.isEmpty ? day : await _withPreview(day)]);
  }

  /// ISO weekdays on which each employee has a "Work – start" schedule.
  Future<Map<int, Set<int>>> _workWeekdays(List<int> userIds) async {
    if (userIds.isEmpty) return const {};
    final dayNames = {for (final d in await _schedules.listDays()) d.id: DayNames.weekdayOf(d.name)};
    final weekdays = <int, Set<int>>{};
    for (final row in await _schedules.schedulesOf(userIds)) {
      final weekday = dayNames[row.dayId];
      if (row.typeName == ScheduleTypeNames.workStart && weekday != null) {
        weekdays.putIfAbsent(row.userId, () => {}).add(weekday);
      }
    }
    return weekdays;
  }

  /// [day] with what each pending correction would count as after rounding.
  Future<TimeRecordDay> _withPreview(TimeRecordDay day) async {
    final policy = await _rounding.policyOn(day.employeeId, day.date.weekday);
    DateTime preview(TimeRecordPending p) => RoundingCalculator.round(
      actual: _clock.wallClockOf(p.requested),
      boundary: p.boundary == RegistrationBoundary.start ? RoundingBoundary.start : RoundingBoundary.finish,
      policy: policy,
    ).registered;
    String local(DateTime t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

    return day.copyWith(
      pending: [
        for (final p in day.pending)
          TimeRecordPending(
            id: p.id,
            boundary: p.boundary,
            requested: p.requested,
            requestedLocal: p.requestedLocal,
            reason: p.reason,
            roundedLocal: local(preview(p)),
            rounded: _clock.utcOf(preview(p)),
          ),
      ],
    );
  }

  /// [days] with their trips and distance (D23, D46) where they had travel.
  /// Looked up once for all of them, not day by day: a period of many days
  /// took one query per day before (2026-12-11).
  Future<List<TimeRecordDay>> _withTrips(List<TimeRecordDay> days) async {
    final kilometres = _kilometres;
    final travel = [for (final day in days) if (day.transportMinutes > 0) day];
    if (kilometres == null || travel.isEmpty) return days;
    var first = travel.first.date, last = travel.first.date;
    for (final day in travel) {
      if (day.date.isBefore(first)) first = day.date;
      if (day.date.isAfter(last)) last = day.date;
    }
    final totals = await kilometres.byUserDay(
      {for (final day in travel) day.employeeId}.toList(),
      _clock.utcOf(DateTime(first.year, first.month, first.day)),
      _clock.utcOf(DateTime(last.year, last.month, last.day + 1)),
    );
    TimeRecordDay withTotals(TimeRecordDay day) {
      final t = day.transportMinutes > 0 ? totals[(day.employeeId, day.date)] : null;
      return t == null ? day : day.copyWith(trips: t.trips, distanceMetres: t.metres, tripsWithoutDistance: t.unknown);
    }

    return [for (final day in days) withTotals(day)];
  }

  static DateTime _parseDate(String? value, String field) {
    if (value == null || !_date.hasMatch(value)) {
      throw ApiException.validation(field, 'Give "$field" as a date, e.g. 2026-10-22.');
    }
    final parsed = DateTime.parse(value);
    return DateTime.utc(parsed.year, parsed.month, parsed.day);
  }
}
