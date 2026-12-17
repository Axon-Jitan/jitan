import 'package:jitan_models/jitan_models.dart';

import '../birthdays/birthday_repository.dart';
import '../companies/company_repository.dart';
import '../employees/employee_repository.dart';
import '../http/api_exception.dart';
import '../time_records/my_day_service.dart';
import '../time_records/time_record_service.dart';
import '../time_records/week_plans.dart';
import '../time_registration/workplace_clock.dart';

/// The HR Dashboard (Figma `1646:2`): calculated when opened, from the same
/// days as Time records and Reports, so the numbers agree. Only what Jitan
/// can calculate; where someone is working has no data on a day yet.
class DashboardService {
  DashboardService({
    required this._days,
    required this._plans,
    required this._employees,
    required this._companies,
    required this._clock,
    this._setupFinished,
    this._birthdays,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final TimeRecordService _days;
  final WeekPlans _plans;
  final EmployeeRepository _employees;
  final CompanyRepository _companies;
  final WorkplaceClock _clock;

  /// Whether Jitan's fixed lists are complete; finished when not given.
  final Future<bool> Function()? _setupFinished;

  /// Birthdays (proposed columns, GAP-17); `null` where the server has none.
  final BirthdayRepository? _birthdays;
  final DateTime Function() _now;

  static final _date = RegExp(r'^\d{4}-\d{2}-\d{2}$');

  /// A period up to this long gets a bar per day (two weeks).
  static const _maxDailyDays = 14;

  /// Up to this long (13 weeks), a bar per calendar week; longer, a bar per
  /// month. So there are never more than 14 bars, each wide enough to carry
  /// its hours (product owner, 2026-12-11).
  static const _maxWeeklyDays = 91;

  static const _toReview = {
    TimeRecordStatus.missingStart,
    TimeRecordStatus.missingFinish,
    TimeRecordStatus.pendingReview,
    TimeRecordStatus.noRegistration,
  };

  /// 400 for a missing, malformed, reversed or too long period.
  Future<Dashboard> dashboard({
    required String? from,
    required String? to,
    required Future<bool> Function(int companyId) mayView,
  }) async {
    final first = _parseDate(from, 'from');
    final last = _parseDate(to, 'to');
    if (last.isBefore(first)) throw const ApiException.validation('to', 'The period ends before it starts.');
    final length = last.difference(first).inDays + 1;
    if (length > Dashboard.maxDays) {
      throw const ApiException.validation('to', 'A period can be at most ${Dashboard.maxDays} days.');
    }

    final companies = [
      for (final company in await _companies.listCompanies())
        if (company.isActive && await mayView(company.id)) company,
    ];
    // Everyone, so past hours match Reports; today and the totals only count
    // who is still active.
    final employees = await _employees.listForCompanies([for (final c in companies) c.id]);
    final active = [
      for (final e in employees)
        if (e.isActive) e,
    ];
    final plans = await _plans.of([for (final e in employees) e.id]);

    final local = _clock.wallClockOf(_now().toUtc());
    final today = DateTime.utc(local.year, local.month, local.day);
    final waitingFrom = today.subtract(const Duration(days: Dashboard.correctionsDays - 1));
    final loadFrom = first.isBefore(waitingFrom) ? first : waitingFrom;
    final loadTo = last.isAfter(today) ? last : today;
    final days = await _days.daysOf(employees, loadFrom, loadTo);
    final byEmployeeDate = {for (final d in days) (d.employeeId, d.date): d};
    final birthdayOf = await _birthdays?.ofUsers([for (final e in active) e.id]) ?? const <int, Birthday>{};

    // Today, and corrections, whatever the period.
    var working = 0, finished = 0, notStarted = 0, corrections = 0;
    final people = <DashboardPerson>[];
    for (final employee in active) {
      final day = byEmployeeDate[(employee.id, today)];
      final plan = plans[employee.id]?[today.weekday];
      final scheduled = WeekPlans.plannedMinutes(plan) != null;
      final DashboardPersonStatus status;
      if (day == null) {
        if (!scheduled) continue;
        status = DashboardPersonStatus.notStarted;
      } else if (day.finish != null) {
        status = DashboardPersonStatus.finished;
      } else if (day.start != null || day.pending.isNotEmpty) {
        status = DashboardPersonStatus.working;
      } else if (scheduled && day.status != TimeRecordStatus.nonWork) {
        status = DashboardPersonStatus.notStarted;
      } else {
        continue;
      }
      switch (status) {
        case DashboardPersonStatus.notStarted:
          notStarted++;
        case DashboardPersonStatus.working:
          working++;
        case DashboardPersonStatus.finished:
          finished++;
      }
      people.add(
        DashboardPerson(
          id: employee.id,
          firstName: employee.firstName,
          lastName: employee.lastName,
          code: employee.code,
          status: status,
          plannedStart: plan?.start,
          start: day?.start?.actualLocal,
          finish: day?.finish?.actualLocal,
          birthdayToday: birthdayOf[employee.id]?.isOn(today) ?? false,
        ),
      );
    }
    people.sort(_todayOrder);

    // Birthdays from today on, soonest first.
    final lastBirthday = DateTime.utc(today.year, today.month, today.day + Dashboard.birthdayDays - 1);
    final birthdays = [
      for (final employee in active)
        if (birthdayOf[employee.id]?.next(today) case final date? when !date.isAfter(lastBirthday))
          DashboardBirthday(
            id: employee.id,
            firstName: employee.firstName,
            lastName: employee.lastName,
            code: employee.code,
            date: date,
          ),
    ]..sort(_birthdayOrder);
    for (final day in days) {
      if (!day.date.isBefore(waitingFrom)) corrections += day.pending.length;
    }

    // The period, up to today.
    final end = last.isBefore(today) ? last : today;
    final buckets = _buckets(first, last, length);
    final registeredIn = List.filled(buckets.length, 0);
    final plannedIn = List.filled(buckets.length, 0);
    var toReview = 0, travel = 0;
    final registeredOf = <int, int>{}, plannedOf = <int, int>{};
    for (final employee in employees) {
      final week = plans[employee.id] ?? const <int, DayPlan>{};
      var bucket = 0;
      for (var date = first; !date.isAfter(end); date = DateTime.utc(date.year, date.month, date.day + 1)) {
        while (date.isAfter(buckets[bucket].to)) {
          bucket++;
        }
        final plan = week[date.weekday];
        final day = byEmployeeDate[(employee.id, date)];
        if (day?.status != TimeRecordStatus.nonWork) {
          final planned = WeekPlans.plannedMinutes(plan) ?? 0;
          plannedIn[bucket] += planned;
          plannedOf[employee.id] = (plannedOf[employee.id] ?? 0) + planned;
        }
        if (day == null) continue;
        // A day still running counts so far; planned counts the whole day.
        final registered =
            MyDayService.registeredMinutes(day, plan?.breakMinutes ?? 0) ??
            MyDayService.workedSoFar(day, plan, _now().toUtc(), _clock) ??
            0;
        registeredIn[bucket] += registered;
        registeredOf[employee.id] = (registeredOf[employee.id] ?? 0) + registered;
        travel += day.transportMinutes;
        if (_toReview.contains(day.status)) toReview++;
      }
    }

    // The period's list, unless the period is just today.
    List<DashboardPeriodPerson>? periodPeople;
    if (first != today || last != today) {
      periodPeople = [
        for (final e in active)
          if ((plannedOf[e.id] ?? 0) > 0 || (registeredOf[e.id] ?? 0) > 0)
            DashboardPeriodPerson(
              id: e.id,
              firstName: e.firstName,
              lastName: e.lastName,
              code: e.code,
              registeredMinutes: registeredOf[e.id] ?? 0,
              plannedMinutes: plannedOf[e.id] ?? 0,
            ),
      ]..sort(_periodOrder);
    }

    int sum(List<int> values) => values.fold(0, (total, v) => total + v);
    return Dashboard(
      setupFinished: await _setupFinished?.call() ?? true,
      working: working,
      finished: finished,
      notStarted: notStarted,
      people: people.take(Dashboard.peopleShown).toList(),
      periodPeople: periodPeople?.take(Dashboard.peopleShown).toList(),
      employees: active.length,
      employeesSetUp: active.where((e) => e.isActivated).length,
      registeredMinutes: sum(registeredIn),
      plannedMinutes: sum(plannedIn),
      bucketSize: _sizeOf(length),
      buckets: [
        for (final (i, bucket) in buckets.indexed)
          DashboardHoursBucket(
            from: bucket.from,
            to: bucket.to,
            registeredMinutes: registeredIn[i],
            plannedMinutes: plannedIn[i],
          ),
      ],
      toReview: toReview,
      correctionsWaiting: corrections,
      travelMinutes: travel,
      birthdays: birthdays,
    );
  }

  /// Soonest first; then by name.
  static int _birthdayOrder(DashboardBirthday a, DashboardBirthday b) {
    final byDate = a.date.compareTo(b.date);
    if (byDate != 0) return byDate;
    final byName = (a.firstName ?? '').compareTo(b.firstName ?? '');
    if (byName != 0) return byName;
    return a.code.compareTo(b.code);
  }

  /// Whose birthday it is first (product owner, 2026-12-17); then who has
  /// not started (earliest scheduled start on top), then who is working and
  /// who finished, each with the latest first; then by name.
  static int _todayOrder(DashboardPerson a, DashboardPerson b) {
    if (a.birthdayToday != b.birthdayToday) return a.birthdayToday ? -1 : 1;
    final byStatus = a.status.index.compareTo(b.status.index);
    if (byStatus != 0) return byStatus;
    final byTime = switch (a.status) {
      DashboardPersonStatus.notStarted => (a.plannedStart ?? '').compareTo(b.plannedStart ?? ''),
      DashboardPersonStatus.working => (b.start ?? '').compareTo(a.start ?? ''),
      DashboardPersonStatus.finished => (b.finish ?? '').compareTo(a.finish ?? ''),
    };
    if (byTime != 0) return byTime;
    final byName = (a.lastName ?? '').compareTo(b.lastName ?? '');
    return byName != 0 ? byName : a.code.compareTo(b.code);
  }

  /// Who is furthest under their planned hours first; then by name.
  static int _periodOrder(DashboardPeriodPerson a, DashboardPeriodPerson b) {
    final byShortfall = (b.plannedMinutes - b.registeredMinutes).compareTo(a.plannedMinutes - a.registeredMinutes);
    if (byShortfall != 0) return byShortfall;
    final byName = (a.lastName ?? '').compareTo(b.lastName ?? '');
    return byName != 0 ? byName : a.code.compareTo(b.code);
  }

  static DashboardBucketSize _sizeOf(int days) => days <= _maxDailyDays
      ? DashboardBucketSize.day
      : days <= _maxWeeklyDays
      ? DashboardBucketSize.week
      : DashboardBucketSize.month;

  static List<({DateTime from, DateTime to})> _buckets(DateTime first, DateTime last, int days) {
    DateTime endOf(DateTime date) => switch (_sizeOf(days)) {
      DashboardBucketSize.day => date,
      DashboardBucketSize.week => DateTime.utc(date.year, date.month, date.day + 7 - date.weekday),
      DashboardBucketSize.month => DateTime.utc(date.year, date.month + 1, 0),
    };
    final buckets = <({DateTime from, DateTime to})>[];
    var from = first;
    while (!from.isAfter(last)) {
      final end = endOf(from);
      final to = end.isAfter(last) ? last : end;
      buckets.add((from: from, to: to));
      from = DateTime.utc(to.year, to.month, to.day + 1);
    }
    return buckets;
  }

  static DateTime _parseDate(String? value, String field) {
    if (value == null || !_date.hasMatch(value)) {
      throw ApiException.validation(field, 'Give "$field" as a date, e.g. 2026-10-22.');
    }
    final parsed = DateTime.tryParse(value);
    if (parsed == null) throw ApiException.validation(field, 'Give "$field" as a date, e.g. 2026-10-22.');
    return DateTime.utc(parsed.year, parsed.month, parsed.day);
  }
}
