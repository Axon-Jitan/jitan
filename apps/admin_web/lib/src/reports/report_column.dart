import 'package:flutter/material.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../customise/customise_panel.dart';
import '../customise/kept_choices.dart';
import '../l10n/admin_text_keys.dart';
import 'report_text.dart';

/// A column of the Reports' Employees table that HR may switch on or off
/// (Figma `1807:1713`, product owner 2026-12-18), in the table's order.
/// Employee is always shown. [flex] is its width against the others.
enum ReportColumn {
  planned(130, 90),
  worked(130, 100),
  difference(130, 100),
  daysWorked(110, 100),
  daysLate(100, 90),
  noRegistration(130, 180),
  missingFinish(130, 160),
  corrected(110, 120),
  travel(120, 100),
  trips(80, 60),
  kilometres(240, 110),
  tripsUnknown(130, 160),
  away(110, 90),
  company(150, 160),
  group(140, 140),
  toReview(180, 130);

  const ReportColumn(this.flex, this.minWidth);

  final int flex;

  /// The narrowest it stays readable; past that the columns slide sideways.
  final double minWidth;

  /// The table as it was before Customise (`1727:2`).
  static const defaults = {planned, worked, difference, kilometres, toReview};

  /// Kept in this browser.
  static const kept = KeptChoices<ReportColumn>('jitan.reports.columns', values, defaults);

  String title(BuildContext context) => context.t(switch (this) {
    planned => AdminTextKeys.reportPlanned,
    worked => AdminTextKeys.reportRegistered,
    difference => AdminTextKeys.reportDifference,
    daysWorked => AdminTextKeys.reportColumnDaysWorked,
    daysLate => AdminTextKeys.reportColumnDaysLate,
    noRegistration => AdminTextKeys.reportColumnNoRegistration,
    missingFinish => AdminTextKeys.reportColumnMissingFinish,
    corrected => AdminTextKeys.reportColumnCorrected,
    travel => AdminTextKeys.reportColumnTravel,
    trips => AdminTextKeys.timeRecordsColumnTrips,
    kilometres => AdminTextKeys.reportColumnKilometres,
    tripsUnknown => AdminTextKeys.reportColumnTripsUnknown,
    away => AdminTextKeys.reportColumnAway,
    company => AdminTextKeys.reportColumnCompany,
    group => AdminTextKeys.reportColumnGroup,
    toReview => AdminTextKeys.reportColumnToReview,
  });

  /// The Customise panel's headings and switches (`1807:1713`).
  static List<CustomiseGroup<ReportColumn>> groups(BuildContext context) {
    CustomiseChoice<ReportColumn> choice(ReportColumn column, [String? noteKey]) =>
        (value: column, name: column.title(context), note: noteKey == null ? null : context.t(noteKey));
    return [
      (
        title: context.t(AdminTextKeys.customiseShown),
        choices: [
          (value: null, name: context.t(AdminTextKeys.reportColumnEmployee), note: context.t(AdminTextKeys.dashboardCustomiseAlways)),
          for (final column in [planned, worked, difference, kilometres, toReview]) choice(column),
        ],
      ),
      (
        title: context.t(AdminTextKeys.customiseGroupDays),
        choices: [for (final column in [daysWorked, daysLate, noRegistration, missingFinish, corrected]) choice(column)],
      ),
      (
        title: context.t(AdminTextKeys.customiseGroupTravel),
        choices: [choice(travel), choice(trips), choice(tripsUnknown, AdminTextKeys.reportColumnTripsUnknownNote), choice(away)],
      ),
      (title: context.t(AdminTextKeys.customiseGroupWho), choices: [choice(company), choice(group)]),
    ];
  }

  /// [e]'s cell. Everything is the server's, only counted or worded here. A
  /// cell with nothing to say stays empty. [companies]: the names of the
  /// companies the page knows.
  Widget cell(BuildContext context, HoursReportEmployee e, Map<int, String> companies) {
    final muted = JitanTextStyles.tableCell.copyWith(color: JitanColors.inkMuted);
    Text text(String value, [TextStyle? style]) =>
        Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: style ?? JitanTextStyles.tableCell);
    String count(bool Function(TimeRecordStatus status) which) => switch (e.days.where((d) => which(d.status)).length) {
      0 => '',
      final n => '$n',
    };
    String hours(int minutes) => minutes == 0 ? '' : ReportText.short(context, minutes);
    // Someone who never registered shows only what was planned.
    if (!e.everRegistered && this != planned && this != toReview && this != company && this != group) return const SizedBox.shrink();
    return switch (this) {
      planned => text(ReportText.hours(context, e.plannedMinutes), e.everRegistered ? null : muted),
      worked => text(ReportText.hours(context, e.registeredMinutes), JitanTextStyles.tableCellStrong),
      difference => text(ReportText.difference(context, e.differenceMinutes), muted),
      daysWorked => text(count((s) => s != TimeRecordStatus.noRegistration && s != TimeRecordStatus.nonWork)),
      daysLate => text(e.daysLate == 0 ? '' : '${e.daysLate}'),
      noRegistration => text(count((s) => s == TimeRecordStatus.noRegistration)),
      missingFinish => text(count((s) => s == TimeRecordStatus.missingFinish)),
      corrected => text(count((s) => s == TimeRecordStatus.corrected)),
      travel => text(hours(e.travelMinutes), muted),
      trips => text(e.trips == 0 ? '' : '${e.trips}'),
      kilometres => ReportText.distanceCell(context, e.trips, e.distanceMetres, e.tripsWithoutDistance),
      tripsUnknown => text(e.tripsWithoutDistance == 0 ? '' : '${e.tripsWithoutDistance}', muted),
      away => text(hours(e.awayMinutes), muted),
      company => text([for (final id in e.companyIds) ?companies[id]].join(', '), muted),
      group => text(e.groups.join(', '), muted),
      toReview => _toReview(context, e),
    };
  }

  static Widget _toReview(BuildContext context, HoursReportEmployee e) {
    if (!e.everRegistered) {
      return Text(
        context.t(AdminTextKeys.reportNoRegistrations),
        overflow: TextOverflow.ellipsis,
        style: JitanTextStyles.tableCell.copyWith(color: JitanColors.inkMuted),
      );
    }
    if (e.daysToReview == 0) return const SizedBox.shrink();
    return Row(
      children: [
        Container(width: 6, height: 6, decoration: const BoxDecoration(color: JitanColors.warning, shape: BoxShape.circle)),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            context.tPlural(AdminTextKeys.reportDays, e.daysToReview),
            overflow: TextOverflow.ellipsis,
            style: JitanTextStyles.tableCell.copyWith(color: JitanColors.warning),
          ),
        ),
      ],
    );
  }
}
