import 'package:jitan_models/jitan_models.dart';

import '../activities/activity_entries.dart';
import '../activities/activity_minutes.dart';
import '../http/api_exception.dart';
import '../time_registration/workplace_clock.dart';
import 'time_record_repository.dart';
import 'time_record_service.dart';
import 'week_plans.dart';

/// The signed-in employee's own days for the Employee App: `GET /me/today`
/// (the "Today" screens) and `GET /me/period` (Period: day, week, month).
/// Every day is built exactly as on HR's Time records
/// ([TimeRecordService.daysOf]), so the employee and HR always see the same
/// status and times.
class MyDayService {
  MyDayService({
    required this._days,
    required this._records,
    required this._plans,
    required this._clock,
    this.activities,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final TimeRecordService _days;
  final TimeRecordRepository _records;
  final WeekPlans _plans;
  final WorkplaceClock _clock;
  final DateTime Function() _now;

  /// The days' activities for Period's timeline; without it the days carry
  /// none (tests that don't need them).
  final ActivityEntries? activities;

  static final _date = RegExp(r'^\d{4}-\d{2}-\d{2}$');

  Future<MyDay> today(int userId) async {
    final date = _today();
    final day = (await _days.daysOf([_me(userId)], date, date)).where((d) => d.date == date).firstOrNull;
    final firstDay = !(await _records.firstRegistrations([userId])).containsKey(userId);
    final plan = (await _weekPlan(userId))[date.weekday];
    return MyDay(
      date: date,
      firstDay: firstDay && day == null,
      scheduledStart: plan?.start,
      scheduledFinish: plan?.finish,
      breakMinutes: plan?.breakMinutes,
      breakStart: plan?.breakStart,
      breakFinish: plan?.breakFinish,
      day: day,
      registeredMinutes: day == null ? null : registeredMinutes(day, plan?.breakMinutes ?? 0),
    );
  }

  /// Every day from [from] to [to] (workplace-local `yyyy-MM-dd`, both
  /// inclusive, at most [MyPeriod.maxDays]): the day as on Time records,
  /// the planned time and break from the schedule, the registered time of
  /// finished days, and the day's activities with how its time splits, with the totals. 400 for a missing, malformed, reversed or too
  /// long period.
  Future<MyPeriod> period(int userId, String? from, String? to) async {
    final first = _parseDate(from, 'from');
    final last = _parseDate(to, 'to');
    if (last.isBefore(first)) throw const ApiException.validation('to', 'The period ends before it starts.');
    if (last.difference(first).inDays + 1 > MyPeriod.maxDays) {
      throw const ApiException.validation('to', 'A period can be at most ${MyPeriod.maxDays} days.');
    }
    final byDate = {for (final d in await _days.daysOf([_me(userId)], first, last)) d.date: d};
    final week = await _weekPlan(userId);
    final lines = await activities?.byDay(userId, first, last) ?? const {};
    final today = _today();
    final days = <MyPeriodDay>[];
    for (var date = first; !date.isAfter(last); date = DateTime.utc(date.year, date.month, date.day + 1)) {
      final plan = week[date.weekday];
      final day = byDate[date];
      days.add(
        MyPeriodDay(
          date: date,
          day: day,
          scheduledStart: plan?.start,
          scheduledFinish: plan?.finish,
          plannedMinutes: WeekPlans.plannedMinutes(plan),
          registeredMinutes: day == null ? null : registeredMinutes(day, plan?.breakMinutes ?? 0),
          breakStart: plan?.breakStart,
          breakMinutes: plan?.breakMinutes,
          activities: lines[date]?.lines ?? const [],
          breakdown: _split(lines[date], day, plan, isToday: date == today),
        ),
      );
    }
    return MyPeriod(from: first, to: last, days: days);
  }

  /// How a day's time splits over the kinds of work and the projects, as on
  /// Home (D39): up to the finish, or up to now while today still runs.
  /// `null` without activities, and for a past day that was never finished:
  /// nobody knows how long its last activity lasted (rule §10).
  ActivityBreakdown? _split(DayActivities? activities, TimeRecordDay? day, DayPlan? plan, {required bool isToday}) {
    if (activities == null || day == null) return null;
    final window = splitWindow(day, _now().toUtc(), isToday: isToday);
    if (window == null) return null;
    final (:from, :until) = window;
    return activities.split(from, day.start?.actual, until, ActivityMinutes.leftOut(_clock, day, ActivityMinutes.breakOf(plan), from, until));
  }

  /// The part of [day] its split counts, as for its total (D22, D47): from
  /// the rounded start to the finish, or to [now] while today still runs;
  /// `null` for a past day never finished. Also HR's day (2026-12-21).
  static ({DateTime? from, DateTime until})? splitWindow(TimeRecordDay day, DateTime now, {required bool isToday}) {
    final finish = day.finish?.rounded ?? day.finish?.actual;
    final until = finish != null && finish.isBefore(now) ? finish : (isToday ? now : null);
    if (until == null) return null;
    return (from: day.start?.rounded ?? day.start?.actual, until: until);
  }

  /// Rounded finish − rounded start − break (D4, D13), never below zero;
  /// the break only on a day of more than 4 hours without travel (D13a);
  /// `null` while the day has no finish, a time is not rounded, or a
  /// correction waits for HR (D31). Time away replaces the break, never both
  /// (D34). Travel is never part of it; it is shown next to it (D46).
  static int? registeredMinutes(TimeRecordDay day, int breakMinutes) {
    final start = day.start?.rounded;
    final finish = day.finish?.rounded;
    if (start == null || finish == null || day.pending.isNotEmpty) return null;
    final dayMinutes = finish.difference(start).inMinutes - day.transportMinutes;
    final worked = dayMinutes - (day.awayMinutes > 0 ? day.awayMinutes : (BreakRule.applies(dayMinutes) ? breakMinutes : 0));
    return worked < 0 ? 0 : worked;
  }

  /// Worked so far on a day still running (status working), up to [now]:
  /// from the rounded start, without the part of the break already passed
  /// (or the time away), finished travel and a trip still under way (D13,
  /// D34, D46): what the phone's Home shows. Calculated when asked, never
  /// stored; once the day is finished [registeredMinutes] counts instead.
  /// `null` for any other day.
  static int? workedSoFar(TimeRecordDay day, DayPlan? plan, DateTime now, WorkplaceClock clock) {
    if (day.status != TimeRecordStatus.working) return null;
    final start = day.start?.rounded ?? day.start?.actual;
    if (start == null) return null;
    final end = day.travellingSince ?? now;
    if (!end.isAfter(start)) return 0;
    final left = ActivityMinutes.leftOut(clock, day, ActivityMinutes.breakOf(plan), start, end);
    final worked = ActivityMinutes.between(clock, start, end, left) - day.transportMinutes;
    return worked < 0 ? 0 : worked;
  }

  /// The employee's schedule by ISO weekday (1 = Monday … 7 = Sunday).
  Future<Map<int, DayPlan>> _weekPlan(int userId) async => (await _plans.of([userId]))[userId] ?? const {};

  DateTime _today() {
    final local = _clock.wallClockOf(_now().toUtc());
    return DateTime.utc(local.year, local.month, local.day);
  }

  /// Only the days' registrations matter here: names, code and companies
  /// are not shown on the phone.
  static EmployeeSummary _me(int userId) => EmployeeSummary(
    id: userId,
    firstName: null,
    lastName: null,
    code: '',
    groups: const [],
    isActive: true,
    isActivated: true,
  );

  static DateTime _parseDate(String? value, String field) {
    if (value == null || !_date.hasMatch(value)) {
      throw ApiException.validation(field, 'Give "$field" as a date, e.g. 2026-10-22.');
    }
    final parsed = DateTime.parse(value);
    return DateTime.utc(parsed.year, parsed.month, parsed.day);
  }
}
