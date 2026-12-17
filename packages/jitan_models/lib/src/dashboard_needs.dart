import 'json_reading.dart';
import 'time_record.dart';
import 'time_registration_write.dart';

/// The part of today the Dashboard's Right now speaks to, from today's
/// schedules (product owner, 2026-12-17): what HR needs to see changes
/// through the day.
enum DashboardDayPart {
  /// Someone's planned start is still to come: who is not in yet, who
  /// started late.
  morning('morning'),

  /// Every planned start has passed and no planned finish yet: where people
  /// are, who travels.
  midday('midday'),

  /// The first planned finish has passed: early finishes and travel.
  afternoon('afternoon'),

  /// Every planned finish has passed: days not finished yet.
  evening('evening');

  const DashboardDayPart(this.wireName);

  final String wireName;

  static DashboardDayPart fromWire(String value) => values.firstWhere(
    (p) => p.wireName == value,
    orElse: () => throw FormatException('Unknown day part "$value".'),
  );
}

/// How today's start was registered: the method of the time that counts
/// (`… – actual – Geofence | QR | Manual`), or added afterwards
/// (`timeRegManualEntry`).
enum DashboardRegisteredBy {
  automatic('automatic'),
  tablet('tablet'),
  app('app'),
  afterwards('afterwards');

  const DashboardRegisteredBy(this.wireName);

  final String wireName;

  static DashboardRegisteredBy fromWire(String value) => values.firstWhere(
    (b) => b.wireName == value,
    orElse: () => throw FormatException('Unknown registration method "$value".'),
  );
}

/// An employee named in one of the Dashboard's Needs you rows.
class DashboardEmployee {
  const DashboardEmployee({required this.id, required this.firstName, required this.lastName, required this.code});

  factory DashboardEmployee.fromJson(Map<String, Object?> json) => DashboardEmployee(
    id: json.readInt('id'),
    firstName: json.readOptionalString('firstName'),
    lastName: json.readOptionalString('lastName'),
    code: json.readString('code'),
  );

  final int id;
  final String? firstName;
  final String? lastName;
  final String code;

  Map<String, Object?> toJson() => {'id': id, 'firstName': firstName, 'lastName': lastName, 'code': code};
}

/// A start or finish added afterwards in the period (`timeRegManualEntry`)
/// that is not a correction: a correction request carries a reason and is
/// counted as a correction.
class DashboardEntry {
  const DashboardEntry({
    required this.employee,
    required this.date,
    required this.boundary,
    required this.time,
  });

  factory DashboardEntry.fromJson(Map<String, Object?> json) => DashboardEntry(
    employee: DashboardEmployee.fromJson(json.readObject('employee')),
    date: TimeRecordDay.parseDate(json.readString('date')),
    boundary: RegistrationBoundary.fromWire(json.readString('boundary')),
    time: json.readString('time'),
  );

  final DashboardEmployee employee;
  final DateTime date;
  final RegistrationBoundary boundary;

  /// Workplace-local `HH:mm`.
  final String time;

  Map<String, Object?> toJson() => {
    'employee': employee.toJson(),
    'date': TimeRecordDay.dateText(date),
    'boundary': boundary.wireName,
    'time': time,
  };
}

/// A Needs you row's people: how many, and the first [DashboardNeeds.shown].
class DashboardNamed<T> {
  const DashboardNamed(this.count, this.items);

  static const empty = DashboardNamed<Never>(0, []);

  final int count;
  final List<T> items;

  bool get isEmpty => count == 0;
}

/// What waits for HR beyond corrections and days to review: who cannot sign
/// in yet after a reset, who has no group or schedule, who needs "Schedules
/// come from", and the times added afterwards in the period.
class DashboardNeeds {
  const DashboardNeeds({
    this.resetPending = const DashboardNamed(0, []),
    this.withoutGroupOrSchedule = const DashboardNamed(0, []),
    this.needsScheduleSource = const DashboardNamed(0, []),
    this.addedAfterwards = const DashboardNamed(0, []),
  });

  factory DashboardNeeds.fromJson(Map<String, Object?> json) {
    DashboardNamed<DashboardEmployee> people(String key) {
      final part = json.readObject(key);
      return DashboardNamed(
        part.readInt('count'),
        part.readObjectList('items').map(DashboardEmployee.fromJson).toList(),
      );
    }

    final entries = json.readObject('addedAfterwards');
    return DashboardNeeds(
      resetPending: people('resetPending'),
      withoutGroupOrSchedule: people('withoutGroupOrSchedule'),
      needsScheduleSource: people('needsScheduleSource'),
      addedAfterwards: DashboardNamed(
        entries.readInt('count'),
        entries.readObjectList('items').map(DashboardEntry.fromJson).toList(),
      ),
    );
  }

  /// How many of a row's people or entries the response names.
  static const shown = 20;

  /// Reset by HR/Admin and no new password yet (CLARIFY-13).
  final DashboardNamed<DashboardEmployee> resetPending;

  /// In no group, or in one group without a schedule.
  final DashboardNamed<DashboardEmployee> withoutGroupOrSchedule;

  /// In several groups, and their schedule follows none of them.
  final DashboardNamed<DashboardEmployee> needsScheduleSource;

  /// Times added afterwards in the period, newest first.
  final DashboardNamed<DashboardEntry> addedAfterwards;

  Map<String, Object?> toJson() {
    Map<String, Object?> part<T>(DashboardNamed<T> named, Object? Function(T) item) => {
      'count': named.count,
      'items': [for (final i in named.items) item(i)],
    };
    return {
      'resetPending': part(resetPending, (e) => e.toJson()),
      'withoutGroupOrSchedule': part(withoutGroupOrSchedule, (e) => e.toJson()),
      'needsScheduleSource': part(needsScheduleSource, (e) => e.toJson()),
      'addedAfterwards': part(addedAfterwards, (e) => e.toJson()),
    };
  }
}
