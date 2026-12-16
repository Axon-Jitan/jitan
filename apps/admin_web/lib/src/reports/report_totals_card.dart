import 'package:flutter/material.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../l10n/admin_text_keys.dart';
import 'report_numbers_card.dart';
import 'report_text.dart';

/// The employees' period in numbers (Figma `HR / Reports V6` `1727:2`):
/// Planned, Worked, Kilometres and Days to review. Someone who never
/// registered anything is not in them: their planned hours are no shortfall.
/// Without a single trip there is no Kilometres (`1727:604`). Days to review, when there are any, open
/// them in Time records ([onReview]).
class ReportTotalsCard extends StatelessWidget {
  const ReportTotalsCard({super.key, required this.employees, required this.onReview});

  final List<HoursReportEmployee> employees;
  final VoidCallback onReview;

  @override
  Widget build(BuildContext context) {
    int sum(int Function(HoursReportEmployee) of) => employees.fold(0, (total, e) => total + of(e));
    final planned = sum((e) => e.everRegistered ? e.plannedMinutes : 0);
    final registered = sum((e) => e.registeredMinutes);
    final trips = sum((e) => e.trips), metres = sum((e) => e.distanceMetres), unknown = sum((e) => e.tripsWithoutDistance);
    final toReview = sum((e) => e.daysToReview);
    return ReportNumbersCard(
      numbers: [
        (context.t(AdminTextKeys.reportPlanned), ReportText.hours(context, planned), JitanColors.ink, null, null),
        (context.t(AdminTextKeys.reportRegistered), ReportText.hours(context, registered), JitanColors.ink, null, null),
        if (trips > 0)
          (
            context.t(AdminTextKeys.reportColumnKilometres),
            ReportText.distance(context, trips, metres, unknown),
            ReportText.distanceUnknown(trips, unknown) ? JitanColors.inkMuted : JitanColors.ink,
            null,
            ReportText.distanceMore(context, trips, unknown),
          ),
        (
          context.t(AdminTextKeys.reportToReview),
          '$toReview',
          toReview > 0 ? JitanColors.warning : JitanColors.ink,
          toReview > 0 ? onReview : null,
          null,
        ),
      ],
    );
  }
}
