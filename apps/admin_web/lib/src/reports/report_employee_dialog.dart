import 'package:flutter/material.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../l10n/admin_text_keys.dart';
import '../period/chosen_period.dart';
import '../period/period_text.dart';
import '../time_records/time_record_card.dart';
import '../time_records/time_record_popup.dart';
import '../time_records/time_record_text.dart';
import 'report_popup_numbers.dart';
import 'report_text.dart';

/// [onLocations] opens the Locations page (a trip whose place has no location
/// yet leads there).
Future<void> showReportEmployeeDialog(
  BuildContext context, {
  required HoursReportEmployee employee,
  required ChosenPeriod period,
  required VoidCallback onLocations,
}) => showJitanSidePanel<void>(
  context,
  builder: (_) => ReportEmployeeDialog(employee: employee, period: period, onLocations: onLocations),
);

/// One employee's period (Figma `HR / Reports V5 — an employee` `1723:158`,
/// trips `HR / Reports V6 — an employee, trips` `1727:234`): their numbers,
/// then their days in one card. Someone who travelled has two tabs, Days and
/// Trips: each trip with its places and its kilometres, or why Jitan has no
/// distance for it. A place without a location is what HR can fix, so that
/// row is amber and opens Locations. 640 wide for every employee; a long
/// period scrolls inside.
class ReportEmployeeDialog extends StatefulWidget {
  const ReportEmployeeDialog({super.key, required this.employee, required this.period, required this.onLocations});

  final HoursReportEmployee employee;
  final ChosenPeriod period;
  final VoidCallback onLocations;

  static const width = 640.0;

  @override
  State<ReportEmployeeDialog> createState() => _ReportEmployeeDialogState();
}

class _ReportEmployeeDialogState extends State<ReportEmployeeDialog> {
  bool _trips = false;

  HoursReportEmployee get _employee => widget.employee;

  static final _muted = JitanTextStyles.tableCell.copyWith(color: JitanColors.inkMuted);

  /// The Trips columns. A long route or reason ends in … at its column's
  /// width (the card would shrink the text otherwise).
  static const _routeWidth = 230.0;
  static const _distanceWidth = 210.0;

  Widget _status(BuildContext context, HoursReportDay day) {
    final away = day.awayMinutes > 0 && day.status == TimeRecordStatus.complete;
    if (away) {
      return Text(context.t(AdminTextKeys.reportDayAway, args: {'time': ReportText.hours(context, day.awayMinutes)}), style: _muted);
    }
    return TimeRecordText.statusLabel(TimeRecordText.status(context, day.status), day.status);
  }

  Widget _days(BuildContext context, bool phone) => TimeRecordCard(
    compact: true,
    widths: phone ? const [64, 108] : const [130, 100, 140],
    labelHeading: context.t(AdminTextKeys.reportColumnDay),
    headings: [
      if (!phone) context.t(AdminTextKeys.reportColumnHours),
      context.t(AdminTextKeys.reportRegistered),
      context.t(AdminTextKeys.reportColumnStatus),
    ],
    rows: [
      for (final day in _employee.days)
        TimeRecordCardRow(
          label: phone ? ReportText.shortDay(context, day.date) : ReportText.day(context, day.date),
          values: [
            if (!phone)
              Text(day.start == null && day.finish == null ? '' : TimeRecordText.range(day.start, day.finish), style: JitanTextStyles.tableCell),
            Text(day.registeredMinutes == null ? '' : ReportText.hours(context, day.registeredMinutes!), style: JitanTextStyles.tableCell),
            _status(context, day),
          ],
        ),
    ],
  );

  /// "Workshop → Engis"; a place Jitan does not know says so.
  String _route(BuildContext context, ReportTrip trip) {
    final unknown = context.t(AdminTextKeys.reportTripPlaceUnknown);
    return context.t(AdminTextKeys.reportTripRoute, args: {'from': trip.fromName ?? unknown, 'to': trip.toName ?? unknown});
  }

  /// Why a trip has no distance, in words; `null` when it has one.
  String? _reason(BuildContext context, ReportTrip trip) => switch (trip.missing) {
    null => null,
    TripDistanceMissing.noLocation => context.t(AdminTextKeys.reportTripNoLocation, args: {'place': trip.placeName ?? ''}),
    TripDistanceMissing.unknownPlace => context.t(AdminTextKeys.reportTripUnknownPlace),
    TripDistanceMissing.noRoute => context.t(AdminTextKeys.reportTripNoRoute),
  };

  void _openLocations() {
    Navigator.of(context).pop();
    widget.onLocations();
  }

  /// A phone keeps the trip and its kilometres; the day, or why there is no
  /// distance, goes on a small line under the trip.
  Widget _tripList(BuildContext context, bool phone) => TimeRecordCard(
    compact: true,
    widths: phone ? const [72] : const [_routeWidth, _distanceWidth],
    labelHeading: context.t(phone ? AdminTextKeys.reportColumnTrip : AdminTextKeys.reportColumnDay),
    headings: [
      if (!phone) context.t(AdminTextKeys.reportColumnTrip),
      context.t(AdminTextKeys.reportColumnKilometres),
    ],
    rows: [
      for (final trip in _employee.tripList)
        _tripRow(context, trip, phone),
    ],
  );

  TimeRecordCardRow _tripRow(BuildContext context, ReportTrip trip, bool phone) {
    final reason = _reason(context, trip);
    final fixable = trip.missing == TripDistanceMissing.noLocation;
    final kilometres = trip.metres == null ? '' : ReportText.distance(context, 1, trip.metres!, 0);
    if (phone) {
      return TimeRecordCardRow(
        label: _route(context, trip),
        detail: reason ?? ReportText.shortDay(context, trip.date),
        detailColor: fixable ? JitanColors.warning : null,
        values: [Text(kilometres, style: JitanTextStyles.tableCell)],
        onTap: fixable ? _openLocations : null,
      );
    }
    return TimeRecordCardRow(
      label: ReportText.shortDay(context, trip.date),
      values: [
        SizedBox(
          width: _routeWidth - 12,
          child: Text(_route(context, trip), maxLines: 1, overflow: TextOverflow.ellipsis, style: JitanTextStyles.tableCell),
        ),
        if (reason == null)
          Text(kilometres, style: JitanTextStyles.tableCell)
        else
          SizedBox(
            width: _distanceWidth,
            child: fixable
                ? Align(
                    alignment: Alignment.centerLeft,
                    child: JitanStatusLabel(label: reason, isPositive: false, color: JitanColors.warning),
                  )
                : Text(reason, maxLines: 1, overflow: TextOverflow.ellipsis, style: _muted),
          ),
      ],
      onTap: fixable ? _openLocations : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final employee = _employee;
    // A phone keeps the day, what it counts and its status.
    final phone = MediaQuery.sizeOf(context).width < JitanDimensions.phoneBreakpoint;
    final travelled = employee.tripList.isNotEmpty;
    return TimeRecordPopup(
      width: ReportEmployeeDialog.width,
      title: ReportText.name(employee),
      subtitle: '${PeriodText.range(context, widget.period.from, widget.period.to)} · ${employee.code}',
      body: [
        ReportPopupNumbers(
          numbers: [
            (context.t(AdminTextKeys.reportPlanned), ReportText.hours(context, employee.plannedMinutes), null, null),
            if (employee.everRegistered) ...[
              (context.t(AdminTextKeys.reportRegistered), ReportText.hours(context, employee.registeredMinutes), null, null),
              (context.t(AdminTextKeys.reportDifference), ReportText.difference(context, employee.differenceMinutes), null, null),
            ],
            if (employee.trips > 0)
              (
                context.t(AdminTextKeys.reportColumnKilometres),
                ReportText.distance(context, employee.trips, employee.distanceMetres, employee.tripsWithoutDistance),
                ReportText.distanceUnknown(employee.trips, employee.tripsWithoutDistance) ? JitanColors.inkMuted : null,
                ReportText.distanceMore(context, employee.trips, employee.tripsWithoutDistance),
              ),
          ],
        ),
        if (travelled) ...[
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: JitanTextTabs<bool>(
              options: [
                (false, context.t(AdminTextKeys.reportTabDays)),
                (true, context.t(AdminTextKeys.reportTabTrips)),
              ],
              height: JitanDimensions.controlHeight,
              value: _trips,
              onChanged: (trips) => setState(() => _trips = trips),
            ),
          ),
          const SizedBox(height: 4),
        ] else
          const SizedBox(height: 18),
        if (travelled && _trips)
          _tripList(context, phone)
        else if (employee.days.isEmpty)
          Text(context.t(AdminTextKeys.reportDaysNone), style: JitanTextStyles.stateMessage)
        else
          _days(context, phone),
      ],
      actions: [
        JitanSecondaryButton(label: context.t(AdminTextKeys.reportClose), onPressed: () => Navigator.of(context).pop()),
      ],
    );
  }
}
