import 'activity.dart';
import 'json_reading.dart';
import 'time_registration_write.dart';

/// The status of an employee's day in Time records (TIME_ENGINE_ANALYSIS
/// D14, D31: calculated from the registrations, never stored).
enum TimeRecordStatus {
  complete('complete'),

  /// Complete, with a time corrected by HR (or an approved employee
  /// correction).
  corrected('corrected'),

  /// The employee corrected a time; it does not count until HR approves it.
  pendingReview('pending_review'),

  /// Started today and not finished yet: no problem, still at work.
  working('working'),

  /// Started on an earlier day and never finished.
  missingFinish('missing_finish'),

  /// Finished without a start.
  missingStart('missing_start'),

  /// HR marked the day as non-work: its registrations are switched off.
  nonWork('non_work'),

  /// A past scheduled working day without any registration (GAP-16: why
  /// can not be recorded yet).
  noRegistration('no_registration'),

  /// Scheduled today and nothing registered yet. Only in HR's Time records
  /// (the Dashboard's "Not started"); the employee's own days never have it.
  notStarted('not_started');

  const TimeRecordStatus(this.wireName);

  final String wireName;

  static TimeRecordStatus fromWire(String value) =>
      values.firstWhere((s) => s.wireName == value, orElse: () => throw FormatException('Unknown time record status "$value".'));
}

/// A finished day against its schedule (D11b): on time, late, or left early.
/// A day both late and left early counts once, as late.
enum DayAttendance {
  onTime('on_time'),
  late('late'),
  leftEarly('left_early');

  const DayAttendance(this.wireName);

  final String wireName;

  static DayAttendance fromWire(String value) =>
      values.firstWhere((a) => a.wireName == value, orElse: () => throw FormatException('Unknown attendance "$value".'));
}

/// How a time was registered: the method of its "actual" `tblTimeRegType`
/// ("Start – actual – Geofence" …), shown as Automatic / QR / Employee.
enum TimeRecordMethod {
  geofence('geofence'),
  qr('qr'),
  manual('manual');

  const TimeRecordMethod(this.wireName);

  final String wireName;

  static TimeRecordMethod fromWire(String value) =>
      values.firstWhere((m) => m.wireName == value, orElse: () => throw FormatException('Unknown method "$value".'));
}

/// Who corrected a time.
enum TimeCorrectionBy {
  /// HR's correction, or the employee's correction once HR approved it.
  hr('hr');

  const TimeCorrectionBy(this.wireName);

  final String wireName;

  static TimeCorrectionBy? fromWire(String? value) => value == null
      ? null
      : values.firstWhere((b) => b.wireName == value, orElse: () => throw FormatException('Unknown corrector "$value".'));
}

/// A day's start or finish as it counts: the time (the registration, or HR's
/// corrected time) and the rounded time stored with it (D4, D7), both UTC.
class TimeRecordTime {
  const TimeRecordTime({
    required this.actualId,
    required this.actual,
    required this.rounded,
    required this.method,
    required this.enteredByHand,
    required this.actualLocal,
    this.roundedLocal,
    this.reason,
    this.correctedBy,
    this.originalLocal,
    this.locationMayBeFaked = false,
  });

  factory TimeRecordTime.fromJson(Map<String, Object?> json) => TimeRecordTime(
    actualId: json.readInt('actualId'),
    actual: DateTime.parse(json.readString('actual')).toUtc(),
    rounded: json['rounded'] == null ? null : DateTime.parse(json.readString('rounded')).toUtc(),
    method: TimeRecordMethod.fromWire(json.readString('method')),
    enteredByHand: json.readBool('enteredByHand'),
    actualLocal: json.readString('actualLocal'),
    roundedLocal: json.readOptionalString('roundedLocal'),
    reason: json.readOptionalString('reason'),
    correctedBy: TimeCorrectionBy.fromWire(json.readOptionalString('correctedBy')),
    originalLocal: json.readOptionalString('originalLocal'),
    locationMayBeFaked: json.readOptionalBool('locationMayBeFaked') ?? false,
  );

  /// `tblTimeReg.timeRegID` of the row that counts (actual or corrected).
  final int actualId;
  final DateTime actual;

  /// `null` when no rounded row was stored with it.
  final DateTime? rounded;

  /// How it was first registered; [TimeRecordMethod.manual] for a time HR
  /// added where nothing was registered.
  final TimeRecordMethod method;

  /// `timeRegManualEntry`: entered afterwards (a correction or the first
  /// day, D30), not tapped or detected when it happened.
  final bool enteredByHand;

  /// `timeRegComment`: why it was corrected.
  final String? reason;

  /// Set when the time is a correction.
  final TimeCorrectionBy? correctedBy;

  /// [actual] and [rounded] in the workplace's local time, `HH:mm`, as the
  /// server converts them (clients never convert times themselves).
  final String actualLocal;
  final String? roundedLocal;

  /// For a corrected time: the registration it replaced (`HH:mm`), if any.
  final String? originalLocal;

  /// The phone said the location of this automatic registration came from an
  /// app that fakes it: HR sees "Location may be faked".
  final bool locationMayBeFaked;

  Map<String, Object?> toJson() => {
    'actualId': actualId,
    'actual': actual.toUtc().toIso8601String(),
    'rounded': rounded?.toUtc().toIso8601String(),
    'method': method.wireName,
    'enteredByHand': enteredByHand,
    'actualLocal': actualLocal,
    'roundedLocal': roundedLocal,
    'reason': reason,
    'correctedBy': correctedBy?.wireName,
    'originalLocal': originalLocal,
    if (locationMayBeFaked) 'locationMayBeFaked': true,
  };
}

/// An employee's correction waiting for HR (D31, Figma `160:338`).
class TimeRecordPending {
  const TimeRecordPending({
    required this.id,
    required this.boundary,
    required this.requested,
    required this.requestedLocal,
    required this.reason,
    this.roundedLocal,
    this.rounded,
  });

  factory TimeRecordPending.fromJson(Map<String, Object?> json) => TimeRecordPending(
    id: json.readInt('id'),
    boundary: RegistrationBoundary.fromWire(json.readString('boundary')),
    requested: DateTime.parse(json.readString('requested')).toUtc(),
    requestedLocal: json.readString('requestedLocal'),
    reason: json.readOptionalString('reason'),
    roundedLocal: json.readOptionalString('roundedLocal'),
    rounded: json['rounded'] == null ? null : DateTime.parse(json.readString('rounded')).toUtc(),
  );

  /// `tblTimeReg.timeRegID` of the employee's row.
  final int id;
  final RegistrationBoundary boundary;
  final DateTime requested;
  final String requestedLocal;
  final String? reason;

  /// What it would count as after rounding with the employee's schedule.
  final String? roundedLocal;

  /// The same moment in UTC, so a running total counts from it as it will
  /// once HR approves: rounded like any registration (D4).
  final DateTime? rounded;

  Map<String, Object?> toJson() => {
    'id': id,
    'boundary': boundary.wireName,
    'requested': requested.toUtc().toIso8601String(),
    'requestedLocal': requestedLocal,
    'reason': reason,
    'roundedLocal': roundedLocal,
    if (rounded != null) 'rounded': rounded!.toUtc().toIso8601String(),
  };
}

/// What happened in a day's timeline.
enum TimeRecordEventKind {
  /// Detected, scanned or tapped when it happened (or the first day).
  registered('registered'),

  /// The employee corrected a time (pending, approved or rejected).
  correctionRequested('correction_requested'),

  /// HR corrected a time or approved the employee's correction.
  corrected('corrected'),

  /// HR rejected the employee's correction.
  rejected('rejected'),

  /// Switched off when HR marked the day as non-work.
  nonWork('non_work');

  const TimeRecordEventKind(this.wireName);

  final String wireName;

  static TimeRecordEventKind fromWire(String value) =>
      values.firstWhere((k) => k.wireName == value, orElse: () => throw FormatException('Unknown event "$value".'));
}

/// One row of a day's detailed timeline: every start and finish stored that
/// day, kept or switched off (nothing is ever deleted).
class TimeRecordEvent {
  const TimeRecordEvent({
    required this.atLocal,
    required this.boundary,
    required this.kind,
    required this.active,
    this.method,
    this.reason,
    this.locationMayBeFaked = false,
  });

  factory TimeRecordEvent.fromJson(Map<String, Object?> json) => TimeRecordEvent(
    atLocal: json.readString('atLocal'),
    boundary: RegistrationBoundary.fromWire(json.readString('boundary')),
    kind: TimeRecordEventKind.fromWire(json.readString('kind')),
    active: json.readBool('active'),
    method: json['method'] == null ? null : TimeRecordMethod.fromWire(json.readString('method')),
    reason: json.readOptionalString('reason'),
    locationMayBeFaked: json.readOptionalBool('locationMayBeFaked') ?? false,
  );

  final String atLocal;
  final RegistrationBoundary boundary;
  final TimeRecordEventKind kind;

  /// `false` for a row switched off (rejected, replaced or non-work).
  final bool active;
  final TimeRecordMethod? method;
  final String? reason;

  /// As [TimeRecordTime.locationMayBeFaked], for this registration.
  final bool locationMayBeFaked;

  Map<String, Object?> toJson() => {
    'atLocal': atLocal,
    'boundary': boundary.wireName,
    'kind': kind.wireName,
    'active': active,
    'method': method?.wireName,
    'reason': reason,
    if (locationMayBeFaked) 'locationMayBeFaked': true,
  };
}

/// One employee's working day in Time records (Figma `160:2`, `160:94`):
/// the first start and the last finish of the workplace-local [date] as they
/// count, the corrections waiting for HR, and the full timeline.
class TimeRecordDay {
  const TimeRecordDay({
    required this.employeeId,
    required this.employeeCode,
    required this.date,
    required this.status,
    this.firstName,
    this.lastName,
    this.start,
    this.finish,
    this.pending = const [],
    this.events = const [],
    this.nonWorkReason,
    this.companyIds = const [],
    this.awayMinutes = 0,
    this.transportMinutes = 0,
    this.travellingSince,
    this.attendance,
    this.trips = 0,
    this.distanceMetres = 0,
    this.tripsWithoutDistance = 0,
    this.plannedStart,
    this.plannedFinish,
    this.workedMinutes,
    this.plannedMinutes,
    this.lateMinutes,
    this.leftEarlyMinutes,
    this.projectName,
    this.groups = const [],
    this.workedSoFarMinutes,
    this.breakdown,
  });

  factory TimeRecordDay.fromJson(Map<String, Object?> json) => TimeRecordDay(
    employeeId: json.readInt('employeeId'),
    firstName: json.readOptionalString('firstName'),
    lastName: json.readOptionalString('lastName'),
    employeeCode: json.readString('employeeCode'),
    date: parseDate(json.readString('date')),
    status: TimeRecordStatus.fromWire(json.readString('status')),
    start: json['start'] == null ? null : TimeRecordTime.fromJson(json.readObject('start')),
    finish: json['finish'] == null ? null : TimeRecordTime.fromJson(json.readObject('finish')),
    pending: json['pending'] == null ? const [] : json.readObjectList('pending').map(TimeRecordPending.fromJson).toList(),
    events: json['events'] == null ? const [] : json.readObjectList('events').map(TimeRecordEvent.fromJson).toList(),
    nonWorkReason: json.readOptionalString('nonWorkReason'),
    companyIds: json['companyIds'] == null ? const [] : json.readIntList('companyIds'),
    awayMinutes: json.readOptionalInt('awayMinutes') ?? 0,
    transportMinutes: json.readOptionalInt('transportMinutes') ?? 0,
    travellingSince: json.readOptionalDateTime('travellingSince')?.toUtc(),
    attendance: switch (json.readOptionalString('attendance')) {
      final String a => DayAttendance.fromWire(a),
      null => null,
    },
    trips: json.readOptionalInt('trips') ?? 0,
    distanceMetres: json.readOptionalInt('distanceMetres') ?? 0,
    tripsWithoutDistance: json.readOptionalInt('tripsWithoutDistance') ?? 0,
    plannedStart: json.readOptionalString('plannedStart'),
    plannedFinish: json.readOptionalString('plannedFinish'),
    workedMinutes: json.readOptionalInt('workedMinutes'),
    plannedMinutes: json.readOptionalInt('plannedMinutes'),
    lateMinutes: json.readOptionalInt('lateMinutes'),
    leftEarlyMinutes: json.readOptionalInt('leftEarlyMinutes'),
    projectName: json.readOptionalString('projectName'),
    groups: json['groups'] == null ? const [] : json.readStringList('groups'),
    workedSoFarMinutes: json.readOptionalInt('workedSoFarMinutes'),
    breakdown: json['breakdown'] == null ? null : ActivityBreakdown.fromJson(json.readObject('breakdown')),
  );

  final int employeeId;
  final String? firstName;
  final String? lastName;
  final String employeeCode;

  /// The workplace-local calendar day, as a UTC-flagged date at midnight
  /// (no time zone meant).
  final DateTime date;
  final TimeRecordStatus status;
  final TimeRecordTime? start;
  final TimeRecordTime? finish;
  final List<TimeRecordPending> pending;
  final List<TimeRecordEvent> events;

  /// Why HR marked the day as non-work.
  final String? nonWorkReason;

  /// The listed companies the employee belongs to: corrections are made in
  /// one of them (company-scoped endpoints).
  final List<int> companyIds;

  /// Minutes between a finish and the next start of the day: time away that
  /// is not work (D34). When there are any, they replace the automatic break.
  final int awayMinutes;

  /// Minutes of finished travel this day (D22). Shown next to the worked
  /// time and never part of it: payroll decides what travel is worth (D46).
  final int transportMinutes;

  /// When the trip still under way started (UTC); `null` when not
  /// travelling. Its time is not worked either, so a running total stands
  /// still meanwhile (D46).
  final DateTime? travellingSince;

  /// For a finished day in HR's Time records: on time, late or left early
  /// against the schedule; `null` otherwise.
  final DayAttendance? attendance;

  /// The day's trips and their normal route (D23), calculated when asked.
  /// [tripsWithoutDistance]: trips whose place or route isn't known, left out
  /// of [distanceMetres].
  final int trips;
  final int distanceMetres;
  final int tripsWithoutDistance;

  /// The work hours of the employee's schedule on this weekday (`HH:mm`,
  /// workplace-local), in HR's Time records only; `null` without a schedule
  /// that day. Shown beside a correction, never used to calculate.
  final String? plannedStart;
  final String? plannedFinish;

  /// What the day counts as worked, in HR's Time records only: the counted
  /// finish less the counted start, the break (or the time away) and travel.
  /// `null` until the day is finished and nothing waits for HR. Calculated by
  /// the server when asked, never stored.
  final int? workedMinutes;

  /// The minutes the schedule plans this weekday (the work window less the
  /// break), in HR's Time records only; `null` without a schedule that day or
  /// on a day HR marked as not a work day. Over or under plan is
  /// [workedMinutes] less this.
  final int? plannedMinutes;

  /// For a finished day in HR's Time records: by how many minutes the actual
  /// start came after the schedule's start, or the actual finish before its
  /// finish, beyond the schedule's tolerance (D11b); `null` when not.
  final int? lateMinutes;
  final int? leftEarlyMinutes;

  /// The project of the day's most recent activity that is not travel, in
  /// HR's Time records only; `null` when that activity is on no project.
  final String? projectName;

  /// The employee's groups (`tblGroup`), in HR's Time records only.
  final List<String> groups;

  /// Worked so far on a day still running, in HR's Time records only: what
  /// the phone's Home shows (2026-12-21). `null` on any other day, where
  /// [workedMinutes] counts.
  final int? workedSoFarMinutes;

  /// How the day's time splits over the kinds of work and the projects, in
  /// HR's Time records only, as on the phone's Period (2026-12-21): up to the
  /// finish, or up to now today. `null` without activities, and for a past
  /// day never finished.
  final ActivityBreakdown? breakdown;

  /// This day with [pending] and the trips replaced; everything else kept.
  TimeRecordDay copyWith({
    List<TimeRecordPending>? pending,
    int? trips,
    int? distanceMetres,
    int? tripsWithoutDistance,
    DayAttendance? attendance,
    String? plannedStart,
    String? plannedFinish,
    int? workedMinutes,
    int? plannedMinutes,
    int? lateMinutes,
    int? leftEarlyMinutes,
    String? projectName,
    List<String>? groups,
    int? workedSoFarMinutes,
    ActivityBreakdown? breakdown,
  }) => TimeRecordDay(
    employeeId: employeeId,
    employeeCode: employeeCode,
    date: date,
    status: status,
    firstName: firstName,
    lastName: lastName,
    start: start,
    finish: finish,
    pending: pending ?? this.pending,
    events: events,
    nonWorkReason: nonWorkReason,
    companyIds: companyIds,
    awayMinutes: awayMinutes,
    transportMinutes: transportMinutes,
    travellingSince: travellingSince,
    attendance: attendance ?? this.attendance,
    trips: trips ?? this.trips,
    distanceMetres: distanceMetres ?? this.distanceMetres,
    tripsWithoutDistance: tripsWithoutDistance ?? this.tripsWithoutDistance,
    plannedStart: plannedStart ?? this.plannedStart,
    plannedFinish: plannedFinish ?? this.plannedFinish,
    workedMinutes: workedMinutes ?? this.workedMinutes,
    plannedMinutes: plannedMinutes ?? this.plannedMinutes,
    lateMinutes: lateMinutes ?? this.lateMinutes,
    leftEarlyMinutes: leftEarlyMinutes ?? this.leftEarlyMinutes,
    projectName: projectName ?? this.projectName,
    groups: groups ?? this.groups,
    workedSoFarMinutes: workedSoFarMinutes ?? this.workedSoFarMinutes,
    breakdown: breakdown ?? this.breakdown,
  );

  Map<String, Object?> toJson() => {
    'employeeId': employeeId,
    'firstName': firstName,
    'lastName': lastName,
    'employeeCode': employeeCode,
    'date': dateText(date),
    'status': status.wireName,
    'start': start?.toJson(),
    'finish': finish?.toJson(),
    if (pending.isNotEmpty) 'pending': [for (final p in pending) p.toJson()],
    if (events.isNotEmpty) 'events': [for (final e in events) e.toJson()],
    'nonWorkReason': nonWorkReason,
    if (companyIds.isNotEmpty) 'companyIds': companyIds,
    if (awayMinutes > 0) 'awayMinutes': awayMinutes,
    if (transportMinutes > 0) 'transportMinutes': transportMinutes,
    if (travellingSince case final at?) 'travellingSince': at.toUtc().toIso8601String(),
    if (attendance case final a?) 'attendance': a.wireName,
    if (trips > 0) 'trips': trips,
    if (distanceMetres > 0) 'distanceMetres': distanceMetres,
    if (tripsWithoutDistance > 0) 'tripsWithoutDistance': tripsWithoutDistance,
    'plannedStart': ?plannedStart,
    'plannedFinish': ?plannedFinish,
    'workedMinutes': ?workedMinutes,
    'plannedMinutes': ?plannedMinutes,
    'lateMinutes': ?lateMinutes,
    'leftEarlyMinutes': ?leftEarlyMinutes,
    'projectName': ?projectName,
    if (groups.isNotEmpty) 'groups': groups,
    'workedSoFarMinutes': ?workedSoFarMinutes,
    if (breakdown case final b?) 'breakdown': b.toJson(),
  };

  /// A `yyyy-MM-dd` date as a UTC-flagged calendar day (no time zone meant).
  static DateTime parseDate(String text) {
    final d = DateTime.parse(text);
    return DateTime.utc(d.year, d.month, d.day);
  }

  /// `yyyy-MM-dd`.
  static String dateText(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
}

/// Response of `GET /time-records`: the days, newest first, then by name.
class TimeRecordList {
  const TimeRecordList({required this.days});

  factory TimeRecordList.fromJson(Map<String, Object?> json) =>
      TimeRecordList(days: json.readObjectList('days').map(TimeRecordDay.fromJson).toList());

  final List<TimeRecordDay> days;

  /// Longest period one request may cover, in days: the same as the
  /// Dashboard's, so Time records offers the same periods (2026-12-11).
  static const maxPeriodDays = 366;

  Map<String, Object?> toJson() => {
    'days': [for (final d in days) d.toJson()],
  };
}

/// Body of `POST /companies/{c}/employees/{u}/time-records/{date}/correct`:
/// HR's corrected start or finish of that day (D7: rounded like any time).
/// [time] is the workplace's local time of that day, `HH:mm`; the server
/// converts it (clients never convert times themselves).
class CorrectTimeRequest {
  const CorrectTimeRequest({required this.boundary, required this.time, required this.reason});

  factory CorrectTimeRequest.fromJson(Map<String, Object?> json) => CorrectTimeRequest(
    boundary: RegistrationBoundary.fromWire(json.readString(fieldBoundary)),
    time: localTime(json.readString(fieldTime)),
    reason: json.readString(fieldReason),
  );

  final RegistrationBoundary boundary;
  final String time;
  final String reason;

  static const fieldBoundary = 'boundary';
  static const fieldTime = 'time';
  static const fieldReason = 'reason';

  /// [text] when it is a valid `HH:mm` (00:00–23:59); [FormatException]
  /// otherwise.
  static String localTime(String text) {
    final match = RegExp(r'^([01]\d|2[0-3]):([0-5]\d)$').firstMatch(text.trim());
    if (match == null) throw FormatException('"$text" is not a time like 08:30.');
    return text.trim();
  }

  Map<String, Object?> toJson() => {fieldBoundary: boundary.wireName, fieldTime: time, fieldReason: reason};
}

/// Body of `…/time-records/{date}/non-work` (Figma `273:166`).
class MarkNonWorkRequest {
  const MarkNonWorkRequest({required this.reason});

  factory MarkNonWorkRequest.fromJson(Map<String, Object?> json) => MarkNonWorkRequest(reason: json.readString(fieldReason));

  final String reason;

  static const fieldReason = 'reason';

  Map<String, Object?> toJson() => {fieldReason: reason};
}
