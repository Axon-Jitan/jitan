import 'json_reading.dart';
import 'dashboard_needs.dart';
import 'time_record.dart';

/// How the hours chart groups a period.
enum DashboardBucketSize {
  day('day'),
  week('week'),
  month('month');

  const DashboardBucketSize(this.wireName);

  final String wireName;

  static DashboardBucketSize fromWire(String value) => values.firstWhere(
    (s) => s.wireName == value,
    orElse: () => throw FormatException('Unknown bucket size "$value".'),
  );
}

/// One bar of the hours chart.
class DashboardHoursBucket {
  const DashboardHoursBucket({
    required this.from,
    required this.to,
    required this.registeredMinutes,
    required this.plannedMinutes,
  });

  factory DashboardHoursBucket.fromJson(Map<String, Object?> json) => DashboardHoursBucket(
    from: TimeRecordDay.parseDate(json.readString('from')),
    to: TimeRecordDay.parseDate(json.readString('to')),
    registeredMinutes: json.readInt('registeredMinutes'),
    plannedMinutes: json.readInt('plannedMinutes'),
  );

  final DateTime from;
  final DateTime to;
  final int registeredMinutes;
  final int plannedMinutes;

  Map<String, Object?> toJson() => {
    'from': TimeRecordDay.dateText(from),
    'to': TimeRecordDay.dateText(to),
    'registeredMinutes': registeredMinutes,
    'plannedMinutes': plannedMinutes,
  };
}

/// What someone scheduled today is doing.
enum DashboardPersonStatus {
  notStarted('notStarted'),
  working('working'),
  finished('finished');

  const DashboardPersonStatus(this.wireName);

  final String wireName;

  static DashboardPersonStatus fromWire(String value) => values.firstWhere(
    (s) => s.wireName == value,
    orElse: () => throw FormatException('Unknown person status "$value".'),
  );
}

/// One row of the Dashboard's Today list: who, and where their day stands.
/// Times are workplace-local "HH:mm" texts, as Time records shows them.
class DashboardPerson {
  const DashboardPerson({
    required this.id,
    required this.firstName,
    required this.lastName,
    required this.code,
    required this.status,
    this.plannedStart,
    this.plannedFinish,
    this.start,
    this.finish,
    this.birthdayToday = false,
    this.startPassed = false,
    this.minutesLate,
    this.minutesEarly,
    this.pastFinish = false,
    this.travellingSince,
    this.registeredBy,
    this.place,
    this.segments = const [],
    this.groups = const [],
  });

  factory DashboardPerson.fromJson(Map<String, Object?> json) => DashboardPerson(
    id: json.readInt('id'),
    firstName: json.readOptionalString('firstName'),
    lastName: json.readOptionalString('lastName'),
    code: json.readString('code'),
    status: DashboardPersonStatus.fromWire(json.readString('status')),
    plannedStart: json.readOptionalString('plannedStart'),
    plannedFinish: json.readOptionalString('plannedFinish'),
    start: json.readOptionalString('start'),
    finish: json.readOptionalString('finish'),
    birthdayToday: json.readOptionalBool('birthdayToday') ?? false,
    startPassed: json.readOptionalBool('startPassed') ?? false,
    minutesLate: json.readOptionalInt('minutesLate'),
    minutesEarly: json.readOptionalInt('minutesEarly'),
    pastFinish: json.readOptionalBool('pastFinish') ?? false,
    travellingSince: json.readOptionalString('travellingSince'),
    registeredBy: switch (json.readOptionalString('registeredBy')) {
      null => null,
      final by => DashboardRegisteredBy.fromWire(by),
    },
    place: json.readOptionalString('place'),
    segments: json['segments'] == null
        ? const []
        : json.readObjectList('segments').map(DashboardSegment.fromJson).toList(),
    groups: json['groups'] == null ? const [] : json.readStringList('groups'),
  );

  final int id;
  final String? firstName;
  final String? lastName;
  final String code;
  final DashboardPersonStatus status;

  /// It is their birthday today: they come first, with a 🎂.
  final bool birthdayToday;

  /// When their schedule starts and finishes today; `null` without one.
  final String? plannedStart;
  final String? plannedFinish;

  /// The actual start and finish, once registered.
  final String? start;
  final String? finish;

  /// Not started, and their planned start has passed.
  final bool startPassed;

  /// Started later than planned, beyond the schedule's arrival margin (D11b).
  final int? minutesLate;

  /// Finished earlier than planned, beyond the leaving margin (D11b).
  final int? minutesEarly;

  /// Still working after their planned finish and its margin.
  final bool pastFinish;

  /// Travelling now, since this workplace-local `HH:mm`.
  final String? travellingSince;

  /// How today's start was registered; `null` before a start.
  final DashboardRegisteredBy? registeredBy;

  /// Where they work now: the project or place of their latest activity,
  /// while working and not travelling; `null` when Jitan doesn't know.
  final String? place;

  /// Their day so far, oldest first: work (at a project or place when an
  /// activity says so) and travel. Empty before a start.
  final List<DashboardSegment> segments;

  /// Their employee groups (`tblGroup`), by name: the timeline's Group filter.
  final List<String> groups;

  Map<String, Object?> toJson() => {
    'id': id,
    'firstName': firstName,
    'lastName': lastName,
    'code': code,
    'status': status.wireName,
    'plannedStart': plannedStart,
    'plannedFinish': plannedFinish,
    'start': start,
    'finish': finish,
    if (birthdayToday) 'birthdayToday': true,
    if (startPassed) 'startPassed': true,
    'minutesLate': ?minutesLate,
    'minutesEarly': ?minutesEarly,
    if (pastFinish) 'pastFinish': true,
    'travellingSince': ?travellingSince,
    'registeredBy': ?registeredBy?.wireName,
    'place': ?place,
    if (segments.isNotEmpty) 'segments': [for (final s in segments) s.toJson()],
    if (groups.isNotEmpty) 'groups': groups,
  };
}

/// One stretch of someone's day on the Dashboard's timeline.
enum DashboardSegmentKind {
  work('work'),
  travel('travel');

  const DashboardSegmentKind(this.wireName);

  final String wireName;

  static DashboardSegmentKind fromWire(String value) => values.firstWhere(
    (k) => k.wireName == value,
    orElse: () => throw FormatException('Unknown segment kind "$value".'),
  );
}

/// From [from] to [to] (workplace-local `HH:mm`; [to] `null` while it goes
/// on), working or travelling. [place] is the project or place worked at,
/// or a trip's destination, when Jitan knows it.
class DashboardSegment {
  const DashboardSegment({required this.from, this.to, required this.kind, this.place, this.project = false});

  factory DashboardSegment.fromJson(Map<String, Object?> json) => DashboardSegment(
    from: json.readString('from'),
    to: json.readOptionalString('to'),
    kind: DashboardSegmentKind.fromWire(json.readString('kind')),
    place: json.readOptionalString('place'),
    project: json.readOptionalBool('project') ?? false,
  );

  final String from;
  final String? to;
  final DashboardSegmentKind kind;
  final String? place;

  /// [place] is a project (D44), not a workplace.
  final bool project;

  Map<String, Object?> toJson() => {
    'from': from,
    'to': ?to,
    'kind': kind.wireName,
    'place': ?place,
    if (project) 'project': true,
  };
}

/// Someone whose birthday falls in the next [Dashboard.birthdayDays] days.
class DashboardBirthday {
  const DashboardBirthday({
    required this.id,
    required this.firstName,
    required this.lastName,
    required this.code,
    required this.date,
  });

  factory DashboardBirthday.fromJson(Map<String, Object?> json) => DashboardBirthday(
    id: json.readInt('id'),
    firstName: json.readOptionalString('firstName'),
    lastName: json.readOptionalString('lastName'),
    code: json.readString('code'),
    date: TimeRecordDay.parseDate(json.readString('date')),
  );

  final int id;
  final String? firstName;
  final String? lastName;
  final String code;

  /// The workplace day they celebrate it (29 February falls on 28 February
  /// in other years).
  final DateTime date;

  Map<String, Object?> toJson() => {
    'id': id,
    'firstName': firstName,
    'lastName': lastName,
    'code': code,
    'date': TimeRecordDay.dateText(date),
  };
}

/// One person in Over and under plan: their hours registered against
/// planned on the period's days so far.
class DashboardPeriodPerson {
  const DashboardPeriodPerson({
    required this.id,
    required this.firstName,
    required this.lastName,
    required this.code,
    required this.registeredMinutes,
    required this.plannedMinutes,
  });

  factory DashboardPeriodPerson.fromJson(Map<String, Object?> json) => DashboardPeriodPerson(
    id: json.readInt('id'),
    firstName: json.readOptionalString('firstName'),
    lastName: json.readOptionalString('lastName'),
    code: json.readString('code'),
    registeredMinutes: json.readInt('registeredMinutes'),
    plannedMinutes: json.readInt('plannedMinutes'),
  );

  final int id;
  final String? firstName;
  final String? lastName;
  final String code;
  final int registeredMinutes;
  final int plannedMinutes;

  Map<String, Object?> toJson() => {
    'id': id,
    'firstName': firstName,
    'lastName': lastName,
    'code': code,
    'registeredMinutes': registeredMinutes,
    'plannedMinutes': plannedMinutes,
  };

  /// Over plan when positive, under when negative.
  int get differenceMinutes => registeredMinutes - plannedMinutes;
}

/// One group or company in By group: its members' hours registered and
/// planned in the period, as Worked vs planned counts them.
class DashboardShare {
  const DashboardShare({required this.name, required this.registeredMinutes, required this.plannedMinutes});

  factory DashboardShare.fromJson(Map<String, Object?> json) => DashboardShare(
    name: json.readString('name'),
    registeredMinutes: json.readInt('registeredMinutes'),
    plannedMinutes: json.readInt('plannedMinutes'),
  );

  final String name;
  final int registeredMinutes;
  final int plannedMinutes;

  Map<String, Object?> toJson() => {
    'name': name,
    'registeredMinutes': registeredMinutes,
    'plannedMinutes': plannedMinutes,
  };
}

/// One project in Hours by project: the hours worked on it in the period,
/// by how many people, and their travel for it, counted apart (D46), as the
/// project report counts them.
class DashboardProject {
  const DashboardProject({
    required this.id,
    required this.name,
    required this.workedMinutes,
    required this.travelMinutes,
    required this.people,
  });

  factory DashboardProject.fromJson(Map<String, Object?> json) => DashboardProject(
    id: json.readInt('id'),
    name: json.readString('name'),
    workedMinutes: json.readInt('workedMinutes'),
    travelMinutes: json.readInt('travelMinutes'),
    people: json.readInt('people'),
  );

  final int id;
  final String name;
  final int workedMinutes;
  final int travelMinutes;
  final int people;

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'workedMinutes': workedMinutes,
    'travelMinutes': travelMinutes,
    'people': people,
  };
}

/// A tablet in Around the company (GAP-09): its scans today from the event
/// log, and when it last checked in. [lastSeen] (UTC) is kept in the
/// server's memory only, so it is `null` after a restart until the tablet
/// checks in again.
class DashboardTablet {
  const DashboardTablet({required this.id, required this.name, required this.scansToday, this.lastSeen});

  factory DashboardTablet.fromJson(Map<String, Object?> json) => DashboardTablet(
    id: json.readInt('id'),
    name: json.readString('name'),
    scansToday: json.readInt('scansToday'),
    lastSeen: json.readOptionalDateTime('lastSeen')?.toUtc(),
  );

  final int id;
  final String name;
  final int scansToday;
  final DateTime? lastSeen;

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'scansToday': scansToday,
    'lastSeen': ?lastSeen?.toUtc().toIso8601String(),
  };
}

/// One line of Recent changes: what HR or Admin did, from `tblEventLog`.
/// [kind] is the event's name (`employee.created`); the website words it.
/// [person] is the employee it was about, [name] the group, company, place,
/// project or tablet. [date] and [time] are workplace-local.
class DashboardChange {
  const DashboardChange({
    required this.kind,
    required this.actor,
    required this.date,
    required this.time,
    this.person,
    this.name,
  });

  factory DashboardChange.fromJson(Map<String, Object?> json) => DashboardChange(
    kind: json.readString('kind'),
    actor: json.readString('actor'),
    date: TimeRecordDay.parseDate(json.readString('date')),
    time: json.readString('time'),
    person: json.readOptionalString('person'),
    name: json.readOptionalString('name'),
  );

  final String kind;

  /// Who did it: their first name, or their code without one.
  final String actor;
  final DateTime date;

  /// `HH:mm`.
  final String time;
  final String? person;
  final String? name;

  Map<String, Object?> toJson() => {
    'kind': kind,
    'actor': actor,
    'date': TimeRecordDay.dateText(date),
    'time': time,
    'person': ?person,
    'name': ?name,
  };
}

/// Visitors in the Dashboard, only where the server has visitors (GAP-10).
class DashboardVisitors {
  const DashboardVisitors({required this.inside, required this.today, required this.inPeriod});

  factory DashboardVisitors.fromJson(Map<String, Object?> json) => DashboardVisitors(
    inside: json.readInt('inside'),
    today: json.readInt('today'),
    inPeriod: json.readInt('inPeriod'),
  );

  /// Checked in and not out.
  final int inside;

  /// Arrived today.
  final int today;

  /// Arrived in the Dashboard's period.
  final int inPeriod;

  Map<String, Object?> toJson() => {'inside': inside, 'today': today, 'inPeriod': inPeriod};
}

/// Response body of `GET /dashboard?from=&to=`. Calculated when opened from
/// the same days as Time records; only what Jitan can calculate.
class Dashboard {
  const Dashboard({
    required this.working,
    required this.finished,
    required this.notStarted,
    required this.people,
    this.overUnder = const [],
    this.groups = const [],
    this.companies = const [],
    this.projects = const [],
    required this.employees,
    required this.employeesSetUp,
    required this.registeredMinutes,
    required this.plannedMinutes,
    required this.bucketSize,
    required this.buckets,
    required this.toReview,
    required this.correctionsWaiting,
    this.travelMinutes = 0,
    this.setupFinished = true,
    this.birthdays = const [],
    this.dayPart = DashboardDayPart.morning,
    this.needs = const DashboardNeeds(),
    this.inactiveEmployees = 0,
    this.workplaces = 0,
    this.projectLocations = 0,
    this.tablets = const [],
    this.visitors,
    this.newPeople = 0,
    this.changes = const [],
  });

  factory Dashboard.fromJson(Map<String, Object?> json) => Dashboard(
    working: json.readInt('working'),
    finished: json.readInt('finished'),
    notStarted: json.readInt('notStarted'),
    people: json.readObjectList('people').map(DashboardPerson.fromJson).toList(),
    overUnder: _listOf(json, 'overUnder', DashboardPeriodPerson.fromJson),
    groups: _listOf(json, 'groups', DashboardShare.fromJson),
    companies: _listOf(json, 'companies', DashboardShare.fromJson),
    projects: _listOf(json, 'projects', DashboardProject.fromJson),
    employees: json.readInt('employees'),
    employeesSetUp: json.readInt('employeesSetUp'),
    registeredMinutes: json.readInt('registeredMinutes'),
    plannedMinutes: json.readInt('plannedMinutes'),
    bucketSize: DashboardBucketSize.fromWire(json.readString('bucketSize')),
    buckets: json.readObjectList('buckets').map(DashboardHoursBucket.fromJson).toList(),
    toReview: json.readInt('toReview'),
    correctionsWaiting: json.readInt('correctionsWaiting'),
    travelMinutes: json.readOptionalInt('travelMinutes') ?? 0,
    setupFinished: json.readOptionalBool('setupFinished') ?? true,
    birthdays: json['birthdays'] == null
        ? const []
        : json.readObjectList('birthdays').map(DashboardBirthday.fromJson).toList(),
    dayPart: switch (json.readOptionalString('dayPart')) {
      null => DashboardDayPart.morning,
      final part => DashboardDayPart.fromWire(part),
    },
    needs: json['needs'] == null ? const DashboardNeeds() : DashboardNeeds.fromJson(json.readObject('needs')),
    inactiveEmployees: json.readOptionalInt('inactiveEmployees') ?? 0,
    workplaces: json.readOptionalInt('workplaces') ?? 0,
    projectLocations: json.readOptionalInt('projectLocations') ?? 0,
    tablets: _listOf(json, 'tablets', DashboardTablet.fromJson),
    visitors: json['visitors'] == null ? null : DashboardVisitors.fromJson(json.readObject('visitors')),
    newPeople: json.readOptionalInt('newPeople') ?? 0,
    changes: _listOf(json, 'changes', DashboardChange.fromJson),
  );

  static List<T> _listOf<T>(Map<String, Object?> json, String key, T Function(Map<String, Object?>) read) =>
      json[key] == null ? const [] : json.readObjectList(key).map(read).toList();

  /// The longest period the Dashboard takes.
  static const maxDays = 366;

  /// How far back a correction still counts as waiting for HR: the
  /// Dashboard counts them in these days, and its link opens them.
  static const correctionsDays = 62;

  /// The days the Birthdays card looks ahead, today included.
  static const birthdayDays = 7;

  // Today, whatever the period.
  final int working;
  final int finished;
  final int notStarted;

  /// Everyone scheduled or registered today: birthdays first, then who has
  /// not started, then who is working, then who finished. The Dashboard
  /// shows a few; Time records has everyone.
  final List<DashboardPerson> people;

  /// Which part of today Right now speaks to.
  final DashboardDayPart dayPart;

  /// What else waits for HR.
  final DashboardNeeds needs;

  /// Active employees whose registered hours differ from planned on the
  /// period's days so far (a day counts once it is over, today once they
  /// finished), most over plan first, most under last.
  final List<DashboardPeriodPerson> overUnder;

  /// Each group (`tblGroup`) with members' hours in the period, most planned
  /// first; someone in several groups counts in each.
  final List<DashboardShare> groups;

  /// The same per company; someone in several companies counts in each.
  final List<DashboardShare> companies;

  /// Projects worked on in the period, most hours first.
  final List<DashboardProject> projects;

  // Now, whatever the period.
  /// Each employee once, also when in several companies.
  final int employees;
  final int employeesSetUp;
  final int correctionsWaiting;

  // The period.
  final int registeredMinutes;
  final int plannedMinutes;

  /// Finished travel in the period, shown next to [registeredMinutes] and
  /// never part of it (D46).
  final int travelMinutes;
  final DashboardBucketSize bucketSize;
  final List<DashboardHoursBucket> buckets;
  final int toReview;

  /// Jitan completed its own fixed lists. `false` only when it could not
  /// (e.g. IT's database account may not add rows): the Dashboard then says
  /// so, once (product owner, 2026-11-12).
  final bool setupFinished;

  /// Birthdays from today to [birthdayDays] days on, soonest first; empty
  /// where the server has no birthdays.
  final List<DashboardBirthday> birthdays;

  // The company as it is now (Figma V11), whatever the period.
  /// Deactivated employees of the viewer's companies.
  final int inactiveEmployees;

  /// Active workplaces and active project locations (D44); shared by every
  /// company.
  final int workplaces;
  final int projectLocations;

  /// Every active tablet, by name.
  final List<DashboardTablet> tablets;

  /// `null` where the server has no visitors.
  final DashboardVisitors? visitors;

  /// Employees added in the period.
  final int newPeople;

  /// What HR and Admin changed last, newest first.
  final List<DashboardChange> changes;

  /// How many lines Recent changes shows.
  static const changesShown = 5;

  int get employeesNotSetUp => employees - employeesSetUp;

  /// Everyone scheduled today.
  int get scheduled => working + finished + notStarted;

  Map<String, Object?> toJson() => {
    'working': working,
    'finished': finished,
    'notStarted': notStarted,
    'people': [for (final person in people) person.toJson()],
    'overUnder': [for (final person in overUnder) person.toJson()],
    'groups': [for (final share in groups) share.toJson()],
    'companies': [for (final share in companies) share.toJson()],
    'projects': [for (final project in projects) project.toJson()],
    'employees': employees,
    'employeesSetUp': employeesSetUp,
    'registeredMinutes': registeredMinutes,
    'plannedMinutes': plannedMinutes,
    'bucketSize': bucketSize.wireName,
    'buckets': [for (final bucket in buckets) bucket.toJson()],
    'toReview': toReview,
    'correctionsWaiting': correctionsWaiting,
    'travelMinutes': travelMinutes,
    'setupFinished': setupFinished,
    'birthdays': [for (final birthday in birthdays) birthday.toJson()],
    'dayPart': dayPart.wireName,
    'needs': needs.toJson(),
    'inactiveEmployees': inactiveEmployees,
    'workplaces': workplaces,
    'projectLocations': projectLocations,
    'tablets': [for (final t in tablets) t.toJson()],
    'visitors': ?visitors?.toJson(),
    'newPeople': newPeople,
    'changes': [for (final c in changes) c.toJson()],
  };
}
