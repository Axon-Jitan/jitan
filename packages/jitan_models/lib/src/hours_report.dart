import 'json_reading.dart';
import 'time_record.dart';

/// One day of an employee's month in the hours report.
class HoursReportDay {
  const HoursReportDay({
    required this.date,
    required this.status,
    this.start,
    this.finish,
    this.registeredMinutes,
    this.awayMinutes = 0,
  });

  factory HoursReportDay.fromJson(Map<String, Object?> json) => HoursReportDay(
    date: TimeRecordDay.parseDate(json.readString('date')),
    status: TimeRecordStatus.fromWire(json.readString('status')),
    start: json.readOptionalString('start'),
    finish: json.readOptionalString('finish'),
    registeredMinutes: json.readOptionalInt('registeredMinutes'),
    awayMinutes: json.readOptionalInt('awayMinutes') ?? 0,
  );

  final DateTime date;
  final TimeRecordStatus status;

  /// Workplace-local rounded times, `HH:mm`.
  final String? start;
  final String? finish;

  /// `null` until the day is finished and nothing waits for HR.
  final int? registeredMinutes;
  final int awayMinutes;

  Map<String, Object?> toJson() => {
    'date': TimeRecordDay.dateText(date),
    'status': status.wireName,
    'start': start,
    'finish': finish,
    'registeredMinutes': registeredMinutes,
    'awayMinutes': awayMinutes,
  };
}

/// One employee's month: what was planned, what was registered, and how many
/// days still need someone to look at them.
class HoursReportEmployee {
  const HoursReportEmployee({
    required this.employeeId,
    required this.code,
    required this.plannedMinutes,
    required this.registeredMinutes,
    required this.daysToReview,
    required this.days,
    this.firstName,
    this.lastName,
    this.trips = 0,
    this.distanceMetres = 0,
    this.tripsWithoutDistance = 0,
    this.travelMinutes = 0,
    this.everRegistered = true,
  });

  factory HoursReportEmployee.fromJson(Map<String, Object?> json) => HoursReportEmployee(
    employeeId: json.readInt('employeeId'),
    firstName: json.readOptionalString('firstName'),
    lastName: json.readOptionalString('lastName'),
    code: json.readString('code'),
    plannedMinutes: json.readInt('plannedMinutes'),
    registeredMinutes: json.readInt('registeredMinutes'),
    daysToReview: json.readInt('daysToReview'),
    days: json.readObjectList('days').map(HoursReportDay.fromJson).toList(),
    trips: json.readOptionalInt('trips') ?? 0,
    distanceMetres: json.readOptionalInt('distanceMetres') ?? 0,
    tripsWithoutDistance: json.readOptionalInt('tripsWithoutDistance') ?? 0,
    travelMinutes: json.readOptionalInt('travelMinutes') ?? 0,
    everRegistered: json['everRegistered'] != false,
  );

  final int employeeId;
  final String? firstName;
  final String? lastName;
  final String code;

  /// The schedule's work time up to today, without non-work days.
  final int plannedMinutes;

  /// Worked: only finished days with nothing waiting for HR, without travel
  /// (D46).
  final int registeredMinutes;
  final int daysToReview;

  /// The days with something to show, newest first.
  final List<HoursReportDay> days;

  /// Transports this month and their normal route (D23, D24).
  final int trips;
  final int distanceMetres;

  /// Trips whose place or route isn't known: [distanceMetres] leaves them out.
  final int tripsWithoutDistance;

  /// Finished travel this month, shown next to [registeredMinutes] and never
  /// part of it (D46).
  final int travelMinutes;

  /// `false` for someone who has never registered anything, in any period:
  /// they do not use Jitan yet, so their planned hours are no shortfall and
  /// stay out of the totals.
  final bool everRegistered;

  int get differenceMinutes => registeredMinutes - plannedMinutes;

  Map<String, Object?> toJson() => {
    'employeeId': employeeId,
    'firstName': firstName,
    'lastName': lastName,
    'code': code,
    'plannedMinutes': plannedMinutes,
    'registeredMinutes': registeredMinutes,
    'daysToReview': daysToReview,
    'days': [for (final day in days) day.toJson()],
    'trips': trips,
    'distanceMetres': distanceMetres,
    'tripsWithoutDistance': tripsWithoutDistance,
    'travelMinutes': travelMinutes,
    if (!everRegistered) 'everRegistered': false,
  };
}

/// Response body of `GET /reports/hours`.
class HoursReport {
  const HoursReport({required this.from, required this.to, required this.employees});

  factory HoursReport.fromJson(Map<String, Object?> json) => HoursReport(
    from: TimeRecordDay.parseDate(json.readString('from')),
    to: TimeRecordDay.parseDate(json.readString('to')),
    employees: json.readObjectList('employees').map(HoursReportEmployee.fromJson).toList(),
  );

  /// The period's first and last day, both included.
  final DateTime from;
  final DateTime to;
  final List<HoursReportEmployee> employees;

  Map<String, Object?> toJson() => {
    'from': TimeRecordDay.dateText(from),
    'to': TimeRecordDay.dateText(to),
    'employees': [for (final employee in employees) employee.toJson()],
  };
}
