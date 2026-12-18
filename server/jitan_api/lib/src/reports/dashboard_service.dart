import 'package:jitan_models/jitan_models.dart';

import '../audit/audit_history_repository.dart';
import '../birthdays/birthday_repository.dart';
import '../companies/company_repository.dart';
import '../employees/employee_repository.dart';
import '../http/api_exception.dart';
import '../time_records/my_day_service.dart';
import '../time_records/time_record_service.dart';
import '../time_records/week_plans.dart';
import '../time_registration/workplace_clock.dart';
import 'dashboard_changes.dart';
import 'dashboard_company_overview.dart';
import 'dashboard_timeline.dart';

/// The HR Dashboard (Figma V10.3): calculated when opened, from the same
/// days as Time records and Reports, so the numbers agree. Only what Jitan
/// can calculate: where someone works comes from their activities (D44).
class DashboardService {
  DashboardService({
    required this._days,
    required this._plans,
    required this._employees,
    required this._companies,
    required this._clock,
    this._setupFinished,
    this._birthdays,
    this._resetPendingOf,
    this._scheduleSourceOf,
    this._activitiesOf,
    this._projectsOf,
    this._placesOf,
    this._visitorsOf,
    this._changesOf,
    this._createdOf,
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

  /// Of the given users without a password, those whose access HR/Admin
  /// reset (`AccountSetupRules.resetPendingAmong`); none when not given.
  final Future<Set<int>> Function(List<int> userIds)? _resetPendingOf;

  /// The group an employee in several groups has their schedule from
  /// (`EmployeeScheduleSync.currentSource`), `null` when none; not asked
  /// when not given.
  final Future<int?> Function(int userId)? _scheduleSourceOf;

  /// The activity lines of the given users between two UTC moments
  /// (`ActivityEntries.ofUsers`): where today's time went. Without it the
  /// timeline knows only starts and finishes.
  final Future<Map<int, List<ActivityEntry>>> Function(List<int> userIds, DateTime from, DateTime to)? _activitiesOf;

  /// The projects the given employees worked on between two dates, both
  /// included (`ProjectReportService.hoursOf`); no Hours by project without it.
  final Future<List<ProjectReportProject>> Function(List<EmployeeSummary> employees, DateTime first, DateTime last)? _projectsOf;

  /// Places and tablets, with each tablet's scans between two UTC moments
  /// (`DashboardCompanyOverview.places`); none when not given.
  final Future<DashboardPlaces> Function(DateTime fromUtc, DateTime toUtc)? _placesOf;

  /// Visitors (`DashboardCompanyOverview.visitors`); `null` and none when
  /// not given or the server has no visitors.
  final Future<DashboardVisitors?> Function({
    required DateTime todayFromUtc,
    required DateTime todayToUtc,
    required DateTime periodFromUtc,
    required DateTime periodToUtc,
  })?
  _visitorsOf;

  /// The newest audit events of [DashboardChanges.kinds] since a UTC moment
  /// (`AuditHistoryRepository.latest`); no Recent changes when not given.
  final Future<List<AuditHistoryRow>> Function(DateTime sinceUtc)? _changesOf;

  /// The employees added between two UTC moments
  /// (`AuditHistoryRepository.targetsOf`); none when not given.
  final Future<Set<int>> Function(DateTime fromUtc, DateTime toUtc)? _createdOf;
  final DateTime Function() _now;

  static final _date = RegExp(r'^\d{4}-\d{2}-\d{2}$');

  /// A period up to this long (three months) gets a point per day on the
  /// Worked vs planned line (product owner, 2026-12-17, Figma V10.2).
  static const _maxDailyDays = 92;

  /// Longer, a point per calendar week (a year has 53 at most); the longest
  /// period is [Dashboard.maxDays].
  static const _maxWeeklyDays = Dashboard.maxDays;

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

    final viewable = [
      for (final company in await _companies.listCompanies())
        if (await mayView(company.id)) company,
    ];
    final companies = [
      for (final company in viewable)
        if (company.isActive) company,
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
    final nowMinute = local.hour * 60 + local.minute;
    final startedToday = [
      for (final e in active)
        if (byEmployeeDate[(e.id, today)]?.start != null) e.id,
    ];
    final activities = startedToday.isEmpty
        ? const <int, List<ActivityEntry>>{}
        : await _activitiesOf?.call(
                startedToday,
                _clock.utcOf(DateTime(today.year, today.month, today.day)),
                _clock.utcOf(DateTime(today.year, today.month, today.day + 1)),
              ) ??
              const <int, List<ActivityEntry>>{};
    final people = <DashboardPerson>[];
    final starts = <int>[], finishes = <int>[];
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
      final plannedStart = _minuteOf(plan?.start), plannedFinish = _minuteOf(plan?.finish);
      if (scheduled) {
        starts.add(plannedStart!);
        finishes.add(plannedFinish!);
      }
      final start = _minuteOf(day?.start?.actualLocal), finish = _minuteOf(day?.finish?.actualLocal);
      final late = start != null && plannedStart != null && start - plannedStart > plan!.startMargin
          ? start - plannedStart
          : null;
      final early = finish != null && plannedFinish != null && plannedFinish - finish > plan!.finishMargin
          ? plannedFinish - finish
          : null;
      final travellingSince = status == DashboardPersonStatus.working ? day?.travellingSince : null;
      final segments = DashboardTimeline.of(
        start: day?.start?.actualLocal,
        finish: day?.finish?.actualLocal,
        activities: activities[employee.id] ?? const [],
        nowMinute: nowMinute,
      );
      people.add(
        DashboardPerson(
          id: employee.id,
          firstName: employee.firstName,
          lastName: employee.lastName,
          code: employee.code,
          status: status,
          plannedStart: plan?.start,
          plannedFinish: plan?.finish,
          start: day?.start?.actualLocal,
          finish: day?.finish?.actualLocal,
          birthdayToday: birthdayOf[employee.id]?.isOn(today) ?? false,
          startPassed: status == DashboardPersonStatus.notStarted && plannedStart != null && nowMinute >= plannedStart,
          minutesLate: late,
          minutesEarly: early,
          pastFinish:
              status == DashboardPersonStatus.working &&
              plannedFinish != null &&
              nowMinute > plannedFinish + plan!.finishMargin,
          travellingSince: travellingSince == null ? null : _hhmm(_clock.wallClockOf(travellingSince)),
          registeredBy: switch (day?.start) {
            null => null,
            final s when s.enteredByHand => DashboardRegisteredBy.afterwards,
            final s => switch (s.method) {
              TimeRecordMethod.geofence => DashboardRegisteredBy.automatic,
              TimeRecordMethod.qr => DashboardRegisteredBy.tablet,
              TimeRecordMethod.manual => DashboardRegisteredBy.app,
            },
          },
          segments: segments,
          place: status == DashboardPersonStatus.working ? DashboardTimeline.placeNow(segments) : null,
          groups: employee.groups.toSet().toList()..sort(),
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
    // Over and under plan: only days that are over, today once finished.
    final overRegistered = <int, int>{}, overPlanned = <int, int>{};
    for (final employee in employees) {
      final week = plans[employee.id] ?? const <int, DayPlan>{};
      var bucket = 0;
      for (var date = first; !date.isAfter(end); date = DateTime.utc(date.year, date.month, date.day + 1)) {
        while (date.isAfter(buckets[bucket].to)) {
          bucket++;
        }
        final plan = week[date.weekday];
        final day = byEmployeeDate[(employee.id, date)];
        final over = date.isBefore(today) || day?.finish != null;
        if (day?.status != TimeRecordStatus.nonWork) {
          final planned = WeekPlans.plannedMinutes(plan) ?? 0;
          plannedIn[bucket] += planned;
          plannedOf[employee.id] = (plannedOf[employee.id] ?? 0) + planned;
          if (over) overPlanned[employee.id] = (overPlanned[employee.id] ?? 0) + planned;
        }
        if (day == null) continue;
        // A day still running counts so far; planned counts the whole day.
        final registered =
            MyDayService.registeredMinutes(day, plan?.breakMinutes ?? 0) ??
            MyDayService.workedSoFar(day, plan, _now().toUtc(), _clock) ??
            0;
        registeredIn[bucket] += registered;
        registeredOf[employee.id] = (registeredOf[employee.id] ?? 0) + registered;
        if (over) overRegistered[employee.id] = (overRegistered[employee.id] ?? 0) + registered;
        travel += day.transportMinutes;
        if (_toReview.contains(day.status)) toReview++;
      }
    }

    final overUnder = [
      for (final e in active)
        if ((overRegistered[e.id] ?? 0) != (overPlanned[e.id] ?? 0))
          DashboardPeriodPerson(
            id: e.id,
            firstName: e.firstName,
            lastName: e.lastName,
            code: e.code,
            registeredMinutes: overRegistered[e.id] ?? 0,
            plannedMinutes: overPlanned[e.id] ?? 0,
          ),
    ]..sort(_overUnderOrder);

    // By group and by company: someone in several counts in each.
    final companyName = {for (final c in companies) c.id: c.name};
    final byGroup = <String, (int, int)>{}, byCompany = <String, (int, int)>{};
    void add(Map<String, (int, int)> to, String name, int registered, int planned) {
      final (r, p) = to[name] ?? (0, 0);
      to[name] = (r + registered, p + planned);
    }

    for (final e in employees) {
      final registered = registeredOf[e.id] ?? 0, planned = plannedOf[e.id] ?? 0;
      if (registered == 0 && planned == 0) continue;
      for (final group in e.groups.toSet()) {
        add(byGroup, group, registered, planned);
      }
      for (final id in e.companyIds.toSet()) {
        if (companyName[id] case final name?) add(byCompany, name, registered, planned);
      }
    }
    List<DashboardShare> shares(Map<String, (int, int)> of) => [
      for (final MapEntry(key: name, value: (registered, planned)) in of.entries)
        DashboardShare(name: name, registeredMinutes: registered, plannedMinutes: planned),
    ]..sort(_shareOrder);

    final projects = end.isBefore(first)
        ? const <ProjectReportProject>[]
        : await _projectsOf?.call(employees, first, end) ?? const <ProjectReportProject>[];

    int sum(List<int> values) => values.fold(0, (total, v) => total + v);
    final named = {for (final e in employees) e.id: e};

    // The company as it is now, and who joined in the period (Figma V11).
    DateTime utcOf(DateTime date) => _clock.utcOf(DateTime(date.year, date.month, date.day));
    DateTime dayAfter(DateTime date) => DateTime.utc(date.year, date.month, date.day + 1);
    final todayFrom = utcOf(today), todayTo = utcOf(dayAfter(today));
    final periodFrom = utcOf(first), periodTo = utcOf(dayAfter(last));
    final places = await _placesOf?.call(todayFrom, todayTo);
    final visitors = await _visitorsOf?.call(
      todayFromUtc: todayFrom,
      todayToUtc: todayTo,
      periodFromUtc: periodFrom,
      periodToUtc: periodTo,
    );
    final created = await _createdOf?.call(periodFrom, periodTo) ?? const <int>{};
    final viewableIds = {for (final c in viewable) c.id};
    final changes = _changesOf == null
        ? const <DashboardChange>[]
        : DashboardChanges.of(
            await _changesOf(_now().toUtc().subtract(const Duration(days: DashboardChanges.lookBackDays))),
            // An employee's change only for who is in the viewer's companies,
            // a company's only for theirs; groups, places, projects and
            // tablets are shared by every company (ENGINEERING_RULES §28a.5).
            visible: (row) => switch ((row.targetId, row.companyId)) {
              (final id?, _) => named.containsKey(id),
              (null, final id?) => viewableIds.contains(id),
              _ => true,
            },
            local: _clock.wallClockOf,
          );
    return Dashboard(
      dayPart: _dayPart(nowMinute, starts, finishes),
      needs: await _needs(active, plans, [
        for (final day in days)
          if (!day.date.isBefore(first) && !day.date.isAfter(end) && named.containsKey(day.employeeId)) day,
      ], named),
      setupFinished: await _setupFinished?.call() ?? true,
      working: working,
      finished: finished,
      notStarted: notStarted,
      people: people,
      overUnder: overUnder,
      groups: shares(byGroup),
      companies: shares(byCompany),
      projects: [
        for (final p in projects)
          if (p.workedMinutes > 0 || p.travelMinutes > 0)
            DashboardProject(
              id: p.project.id,
              name: p.project.name,
              workedMinutes: p.workedMinutes,
              travelMinutes: p.travelMinutes,
              people: p.employees.length,
            ),
      ]..sort(_projectOrder),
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
      inactiveEmployees: employees.length - active.length,
      workplaces: places?.workplaces ?? 0,
      projectLocations: places?.projectLocations ?? 0,
      tablets: places?.tablets ?? const [],
      visitors: visitors,
      newPeople: created.where(named.containsKey).length,
      changes: changes,
    );
  }

  /// Which part of today it is by today's schedules: morning while a
  /// planned start is still to come, midday until the first planned finish,
  /// afternoon until the last, then evening (product owner, 2026-12-17).
  static DashboardDayPart _dayPart(int now, List<int> starts, List<int> finishes) {
    if (starts.isEmpty) return DashboardDayPart.midday;
    int max(List<int> v) => v.reduce((a, b) => a > b ? a : b);
    int min(List<int> v) => v.reduce((a, b) => a < b ? a : b);
    if (now < max(starts)) return DashboardDayPart.morning;
    if (now < min(finishes)) return DashboardDayPart.midday;
    if (now < max(finishes)) return DashboardDayPart.afternoon;
    return DashboardDayPart.evening;
  }

  /// Who cannot sign in after a reset, who has no group or schedule, who
  /// needs "Schedules come from", and the times added afterwards in [days].
  Future<DashboardNeeds> _needs(
    List<EmployeeSummary> active,
    Map<int, Map<int, DayPlan>> plans,
    List<TimeRecordDay> days,
    Map<int, EmployeeSummary> named,
  ) async {
    DashboardEmployee of(EmployeeSummary e) =>
        DashboardEmployee(id: e.id, firstName: e.firstName, lastName: e.lastName, code: e.code);
    DashboardNamed<T> first<T>(List<T> all) => DashboardNamed(all.length, all.take(DashboardNeeds.shown).toList());
    final byName = [...active]..sort(_employeeOrder);

    final reset = await _resetPendingOf?.call([
      for (final e in byName)
        if (!e.isActivated) e.id,
    ]) ?? const <int>{};
    final withoutGroupOrSchedule = [
      for (final e in byName)
        if (e.groups.isEmpty || (e.groups.length == 1 && (plans[e.id]?.isEmpty ?? true))) of(e),
    ];
    final needsSource = <DashboardEmployee>[];
    if (_scheduleSourceOf case final sourceOf?) {
      for (final e in byName) {
        if (e.groups.length > 1 && await sourceOf(e.id) == null) needsSource.add(of(e));
      }
    }
    final entries = <DashboardEntry>[
      for (final day in days)
        for (final (boundary, time) in [
          (RegistrationBoundary.start, day.start),
          (RegistrationBoundary.finish, day.finish),
        ])
          if (time != null && time.enteredByHand && time.correctedBy == null)
            DashboardEntry(
              employee: of(named[day.employeeId]!),
              date: day.date,
              boundary: boundary,
              time: time.actualLocal,
            ),
    ]..sort(_entryOrder);
    return DashboardNeeds(
      resetPending: first([
        for (final e in byName)
          if (reset.contains(e.id)) of(e),
      ]),
      withoutGroupOrSchedule: first(withoutGroupOrSchedule),
      needsScheduleSource: first(needsSource),
      addedAfterwards: first(entries),
    );
  }

  static int _employeeOrder(EmployeeSummary a, EmployeeSummary b) {
    final byName = (a.lastName ?? '').compareTo(b.lastName ?? '');
    if (byName != 0) return byName;
    final byFirst = (a.firstName ?? '').compareTo(b.firstName ?? '');
    return byFirst != 0 ? byFirst : a.code.compareTo(b.code);
  }

  /// Newest first: the latest day, the latest time.
  static int _entryOrder(DashboardEntry a, DashboardEntry b) {
    final byDate = b.date.compareTo(a.date);
    if (byDate != 0) return byDate;
    final byTime = b.time.compareTo(a.time);
    return byTime != 0 ? byTime : a.employee.code.compareTo(b.employee.code);
  }

  static int? _minuteOf(String? hhmm) {
    final match = RegExp(r'^(\d\d):(\d\d)$').firstMatch(hhmm ?? '');
    return match == null ? null : int.parse(match.group(1)!) * 60 + int.parse(match.group(2)!);
  }

  static String _hhmm(DateTime local) =>
      '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';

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
  /// Most over plan first, most under last.
  static int _overUnderOrder(DashboardPeriodPerson a, DashboardPeriodPerson b) {
    final byDifference = b.differenceMinutes.compareTo(a.differenceMinutes);
    if (byDifference != 0) return byDifference;
    final byName = (a.lastName ?? '').compareTo(b.lastName ?? '');
    return byName != 0 ? byName : a.code.compareTo(b.code);
  }

  /// Most planned first, then by name.
  static int _shareOrder(DashboardShare a, DashboardShare b) {
    final byPlanned = b.plannedMinutes.compareTo(a.plannedMinutes);
    return byPlanned != 0 ? byPlanned : a.name.compareTo(b.name);
  }

  /// Most hours first, then by name.
  static int _projectOrder(DashboardProject a, DashboardProject b) {
    final byHours = b.workedMinutes.compareTo(a.workedMinutes);
    return byHours != 0 ? byHours : a.name.compareTo(b.name);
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
