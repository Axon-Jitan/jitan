import 'package:flutter/material.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../customise/customise_panel.dart';
import '../l10n/admin_text_keys.dart';
import '../reports/report_text.dart';
import 'attendance_mark.dart';
import 'time_record_column.dart';
import 'time_record_text.dart';

/// What each [TimeRecordColumn] is called and shows (Figma `1807:2`,
/// `1807:1251`). Every number is the server's: this only words it. A cell
/// with nothing to say stays empty.
abstract final class TimeRecordColumnCells {
  /// The column's name above the rows.
  static String title(BuildContext context, TimeRecordColumn column) => context.t(switch (column) {
    TimeRecordColumn.counted => AdminTextKeys.timeRecordsColumnRounded,
    TimeRecordColumn.actual => AdminTextKeys.timeRecordsColumnActual,
    TimeRecordColumn.planned => AdminTextKeys.timeRecordsColumnPlanned,
    TimeRecordColumn.worked => AdminTextKeys.timeRecordsColumnWorked,
    TimeRecordColumn.overUnder => AdminTextKeys.timeRecordsColumnOverUnder,
    TimeRecordColumn.lateOrEarly => AdminTextKeys.timeRecordsColumnLateOrEarly,
    TimeRecordColumn.status => AdminTextKeys.timeRecordsColumnStatus,
    TimeRecordColumn.method => AdminTextKeys.timeRecordsColumnHowRegistered,
    TimeRecordColumn.corrected => AdminTextKeys.timeRecordsColumnCorrected,
    TimeRecordColumn.nonWorkReason => AdminTextKeys.timeRecordsColumnNonWork,
    TimeRecordColumn.away => AdminTextKeys.timeRecordsColumnAway,
    TimeRecordColumn.transport => AdminTextKeys.timeRecordsColumnTransport,
    TimeRecordColumn.trips => AdminTextKeys.timeRecordsColumnTrips,
    TimeRecordColumn.kilometres => AdminTextKeys.timeRecordsColumnKilometres,
    TimeRecordColumn.code => AdminTextKeys.timeRecordsColumnCode,
    TimeRecordColumn.company => AdminTextKeys.timeRecordsColumnCompany,
    TimeRecordColumn.group => AdminTextKeys.timeRecordsColumnGroup,
    TimeRecordColumn.project => AdminTextKeys.timeRecordsColumnProject,
  });

  /// The Customise panel's headings and switches (`1807:2`).
  static List<CustomiseGroup<TimeRecordColumn>> groups(BuildContext context) {
    CustomiseChoice<TimeRecordColumn> choice(TimeRecordColumn column, [String? nameKey, String? noteKey]) => (
      value: column,
      name: nameKey == null ? title(context, column) : context.t(nameKey),
      note: noteKey == null ? null : context.t(noteKey),
    );
    return [
      (
        title: context.t(AdminTextKeys.customiseShown),
        choices: [
          (
            value: null,
            name: context.t(AdminTextKeys.timeRecordsColumnEmployee),
            note: context.t(AdminTextKeys.dashboardCustomiseAlways),
          ),
          choice(TimeRecordColumn.counted),
          choice(TimeRecordColumn.worked),
          choice(TimeRecordColumn.status),
        ],
      ),
      (
        title: context.t(AdminTextKeys.customiseGroupTimes),
        choices: [
          choice(TimeRecordColumn.actual, AdminTextKeys.timeRecordsChoiceActual, AdminTextKeys.timeRecordsChoiceActualNote),
          choice(TimeRecordColumn.planned, null, AdminTextKeys.timeRecordsChoicePlannedNote),
          choice(TimeRecordColumn.lateOrEarly, null, AdminTextKeys.timeRecordsChoiceLateOrEarlyNote),
          choice(TimeRecordColumn.overUnder, null, AdminTextKeys.timeRecordsChoiceOverUnderNote),
        ],
      ),
      (
        title: context.t(AdminTextKeys.customiseGroupRegistered),
        choices: [
          choice(TimeRecordColumn.method, null, AdminTextKeys.timeRecordsChoiceMethodNote),
          choice(TimeRecordColumn.corrected, null, AdminTextKeys.timeRecordsChoiceCorrectedNote),
          choice(TimeRecordColumn.nonWorkReason, AdminTextKeys.timeRecordsChoiceNonWork, AdminTextKeys.timeRecordsChoiceNonWorkNote),
        ],
      ),
      (
        title: context.t(AdminTextKeys.customiseGroupTravel),
        choices: [
          choice(TimeRecordColumn.away),
          choice(TimeRecordColumn.transport),
          choice(TimeRecordColumn.trips),
          choice(TimeRecordColumn.kilometres),
        ],
      ),
      (
        title: context.t(AdminTextKeys.customiseGroupWhoWhat),
        choices: [
          choice(TimeRecordColumn.code, AdminTextKeys.timeRecordsChoiceCode),
          choice(TimeRecordColumn.company),
          choice(TimeRecordColumn.group),
          choice(TimeRecordColumn.project, null, AdminTextKeys.timeRecordsChoiceProjectNote),
        ],
      ),
    ];
  }

  /// [day]'s cell in [column]. [companies]: the names of the companies the
  /// page knows, for the Company column.
  static Widget cell(BuildContext context, TimeRecordColumn column, TimeRecordDay day, Map<int, String> companies) {
    final muted = JitanTextStyles.tableCell.copyWith(color: JitanColors.inkMuted);
    Text text(String value, [TextStyle? style]) =>
        Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: style ?? JitanTextStyles.tableCell);
    final open = day.status == TimeRecordStatus.working;
    // Nothing registered: the time columns stay empty (no row of dashes).
    final none = day.start == null && day.finish == null;
    return switch (column) {
      TimeRecordColumn.counted => text(none ? '' : TimeRecordText.range(day.start?.roundedLocal, day.finish?.roundedLocal, open: open)),
      TimeRecordColumn.actual => text(none ? '' : TimeRecordText.range(day.start?.actualLocal, day.finish?.actualLocal, open: open), muted),
      TimeRecordColumn.planned => text(switch ((day.plannedStart, day.plannedFinish)) {
        (final String from, final String to) => TimeRecordText.range(from, to),
        _ => '',
      }, muted),
      // What the day counts as, once it is finished.
      TimeRecordColumn.worked => text(day.workedMinutes == null ? '' : ReportText.hours(context, day.workedMinutes!), muted),
      TimeRecordColumn.overUnder => text(switch ((day.workedMinutes, day.plannedMinutes)) {
        (final int worked, final int planned) when worked == planned => context.t(AdminTextKeys.timeRecordsCellOnPlan),
        (final int worked, final int planned) => '${worked > planned ? '+' : '−'}${ReportText.short(context, (worked - planned).abs())}',
        _ => '',
      }, muted),
      TimeRecordColumn.lateOrEarly => text(
        [
          if (day.lateMinutes case final late?) context.t(AdminTextKeys.timeRecordsCellLate, args: {'time': ReportText.short(context, late)}),
          if (day.leftEarlyMinutes case final early?)
            context.t(AdminTextKeys.timeRecordsCellLeftEarly, args: {'time': ReportText.short(context, early)}),
        ].join(' · '),
        JitanTextStyles.tableCell.copyWith(color: JitanColors.warning),
      ),
      TimeRecordColumn.status => _status(context, day),
      TimeRecordColumn.method => text(switch (day.start?.method ?? day.finish?.method) {
        final TimeRecordMethod method => TimeRecordText.method(context, method),
        null => '',
      }, muted),
      TimeRecordColumn.corrected => text(switch ([?day.start, ?day.finish]) {
        final times when times.any((t) => t.correctedBy == TimeCorrectionBy.hr) => context.t(AdminTextKeys.timeRecordsCellByHr),
        final times when times.any((t) => t.enteredByHand) => context.t(AdminTextKeys.timeRecordsCellByHand),
        _ => '',
      }, muted),
      TimeRecordColumn.nonWorkReason => text(day.nonWorkReason ?? '', muted),
      TimeRecordColumn.away => text(day.awayMinutes == 0 ? '' : ReportText.short(context, day.awayMinutes), muted),
      TimeRecordColumn.transport => text(day.transportMinutes == 0 ? '' : ReportText.short(context, day.transportMinutes), muted),
      TimeRecordColumn.trips => text(day.trips == 0 ? '' : '${day.trips}', muted),
      TimeRecordColumn.kilometres => ReportText.distanceCell(context, day.trips, day.distanceMetres, day.tripsWithoutDistance),
      TimeRecordColumn.code => text(day.employeeCode, muted),
      TimeRecordColumn.company => text([for (final id in day.companyIds) ?companies[id]].join(', '), muted),
      TimeRecordColumn.group => text(day.groups.join(', '), muted),
      TimeRecordColumn.project => text(day.projectName ?? ''),
    };
  }


  /// "Not started · from 08:30", or the status; on time needs no mark, only
  /// what HR should notice.
  static Widget _status(BuildContext context, TimeRecordDay day, {bool mark = true}) {
    final status = switch (day.plannedStart) {
      final String from when day.status == TimeRecordStatus.notStarted => context.t(
        AdminTextKeys.timeRecordsStatusNotStartedFrom,
        args: {'time': from},
      ),
      _ => TimeRecordText.status(context, day.status),
    };
    return Row(
      spacing: 8,
      children: [
        Flexible(child: TimeRecordText.statusLabel(status, day.status)),
        if (mark)
          if (day.attendance case final attendance? when attendance != DayAttendance.onTime)
            Flexible(child: AttendanceMark(attendance: attendance)),
      ],
    );
  }

  /// The status on a phone: without the mark, as before Customise.
  static Widget phoneStatus(BuildContext context, TimeRecordDay day) => _status(context, day, mark: false);
}
