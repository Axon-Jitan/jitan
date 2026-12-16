import 'package:jitan_core/jitan_core.dart';
import 'package:jitan_models/jitan_models.dart';

import '../l10n/admin_text_keys.dart';
import '../schedules/schedule_summary_text.dart';

/// The "Work hours" of a group in the groups list: its days and hours
/// ("Mon–Fri 08:00–16:30"), or that it has none yet.
String groupScheduleText(Translations t, GroupSchedule? schedule) => switch (schedule) {
  null => t.t(AdminTextKeys.groupsScheduleNone),
  GroupSchedule(status: GroupScheduleStatus.employeesDiffer) => '',
  GroupSchedule(status: GroupScheduleStatus.noSchedule || GroupScheduleStatus.noSingleGroupEmployees) => t.t(AdminTextKeys.groupsScheduleNone),
  GroupSchedule(:final variants) when variants.single.workDays.isEmpty => t.t(AdminTextKeys.groupsScheduleNone),
  GroupSchedule(:final variants) => workHoursDaysSummary(t, variants.single),
};

/// Whether [schedule] is the group's own work hours (not "No work hours yet" or
/// "Different hours"), shown in ink, not muted.
bool groupHasOwnHours(GroupSchedule schedule) =>
    schedule.status == GroupScheduleStatus.configured && schedule.variants.single.workDays.isNotEmpty;
