import 'json_reading.dart';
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
    this.start,
    this.finish,
  });

  factory DashboardPerson.fromJson(Map<String, Object?> json) => DashboardPerson(
    id: json.readInt('id'),
    firstName: json.readOptionalString('firstName'),
    lastName: json.readOptionalString('lastName'),
    code: json.readString('code'),
    status: DashboardPersonStatus.fromWire(json.readString('status')),
    plannedStart: json.readOptionalString('plannedStart'),
    start: json.readOptionalString('start'),
    finish: json.readOptionalString('finish'),
  );

  final int id;
  final String? firstName;
  final String? lastName;
  final String code;
  final DashboardPersonStatus status;

  /// When their schedule starts today; `null` without a start in it.
  final String? plannedStart;

  /// The actual start and finish, once registered.
  final String? start;
  final String? finish;

  Map<String, Object?> toJson() => {
    'id': id,
    'firstName': firstName,
    'lastName': lastName,
    'code': code,
    'status': status.wireName,
    'plannedStart': plannedStart,
    'start': start,
    'finish': finish,
  };
}

/// One person in the Dashboard's list for a period longer than today:
/// their hours worked against planned in it.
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
}

/// Response body of `GET /dashboard?from=&to=`. Calculated when opened from
/// the same days as Time records; only what Jitan can calculate.
class Dashboard {
  const Dashboard({
    required this.working,
    required this.finished,
    required this.notStarted,
    required this.people,
    this.periodPeople,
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
  });

  factory Dashboard.fromJson(Map<String, Object?> json) => Dashboard(
    working: json.readInt('working'),
    finished: json.readInt('finished'),
    notStarted: json.readInt('notStarted'),
    people: json.readObjectList('people').map(DashboardPerson.fromJson).toList(),
    periodPeople: json['periodPeople'] == null
        ? null
        : json.readObjectList('periodPeople').map(DashboardPeriodPerson.fromJson).toList(),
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
  );

  /// The longest period the Dashboard takes.
  static const maxDays = 366;

  /// How far back a correction still counts as waiting for HR: the
  /// Dashboard counts them in these days, and its link opens them.
  static const correctionsDays = 62;

  /// How many people the Today list holds at most; Time records has everyone.
  static const peopleShown = 7;

  // Today, whatever the period.
  final int working;
  final int finished;
  final int notStarted;

  /// The first [peopleShown] of today: who has not started, then who is
  /// working, then who finished.
  final List<DashboardPerson> people;

  /// The period's list when the period is not just today: the first
  /// [peopleShown] active employees, furthest under their planned hours
  /// first. `null` when the period is today: the list is then [people].
  final List<DashboardPeriodPerson>? periodPeople;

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

  int get employeesNotSetUp => employees - employeesSetUp;

  /// Everyone scheduled today.
  int get scheduled => working + finished + notStarted;

  Map<String, Object?> toJson() => {
    'working': working,
    'finished': finished,
    'notStarted': notStarted,
    'people': [for (final person in people) person.toJson()],
    if (periodPeople case final list?) 'periodPeople': [for (final person in list) person.toJson()],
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
  };
}
