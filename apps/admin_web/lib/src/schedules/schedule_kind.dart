import 'package:jitan_models/jitan_models.dart';

/// The two kinds of schedule HR sets for a group.
enum ScheduleKind { workHours, breaks }

/// Whether [group] already has a schedule of [kind].
bool hasSchedule(GroupSchedule group, ScheduleKind kind) =>
    (group.status == GroupScheduleStatus.configured || group.status == GroupScheduleStatus.employeesDiffer) &&
    switch (kind) {
      ScheduleKind.workHours => group.variants.any((v) => v.workDays.isNotEmpty),
      ScheduleKind.breaks => group.variants.any((v) => v.breaks.isNotEmpty),
    };
