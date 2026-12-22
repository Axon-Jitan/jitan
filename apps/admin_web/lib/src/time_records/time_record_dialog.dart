import 'package:flutter/material.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../l10n/admin_text_keys.dart';
import 'time_correction_flow.dart';
import 'time_record_card.dart';
import 'time_record_day_split.dart';
import 'time_record_popup.dart';
import 'time_record_text.dart';
import 'time_record_timeline.dart';

/// Opens a day. Returns the correction HR chose from it ("Correct time" or
/// "Review correction"), or `null` when HR only closed it.
Future<TimeCorrectionStep?> showTimeRecordDialog(BuildContext context, {required TimeRecordDay day, required bool mayCorrect}) =>
    showJitanSidePanel<TimeCorrectionStep>(context, builder: (_) => TimeRecordDialog(day: day, mayCorrect: mayCorrect));

/// Figma `1914:3` (2026-12-21; `1566:2` before): the employee and the day;
/// first what counts (so far, while it runs) of what was planned; what the
/// day went on, as on the phone; one list of the start and finish as
/// registered (actual) and as they count (rounded), with how each was
/// registered, then time away and travel (D34, D46) when there is any; what
/// happened, step by step; and "Correct time" (or "Review correction" while
/// the employee's correction waits, D31). A time entered afterwards or
/// corrected shows its reason (D30).
class TimeRecordDialog extends StatefulWidget {
  const TimeRecordDialog({super.key, required this.day, required this.mayCorrect});

  final TimeRecordDay day;

  /// `false` hides the correction button (no company to correct it in).
  final bool mayCorrect;

  @override
  State<TimeRecordDialog> createState() => _TimeRecordDialogState();
}

class _TimeRecordDialogState extends State<TimeRecordDialog> {
  bool _timeline = false;

  TimeRecordDay get day => widget.day;

  @override
  Widget build(BuildContext context) => TimeRecordPopup(
    title: TimeRecordText.name(day),
    subtitle: context.t(
      AdminTextKeys.timeRecordDaySubtitle,
      args: {'date': TimeRecordText.dayDate(context, day.date), 'status': TimeRecordText.statusLine(context, day)},
    ),
    body: [
      if (_head(context) case final head?) ...[head, const SizedBox(height: 28)],
      // One list (Figma 1914:3): a single line between the times and the rest.
      TimeRecordCard(
        widths: const [110, 110],
        headings: [context.t(AdminTextKeys.timeRecordCardActual), context.t(AdminTextKeys.timeRecordCardRounded)],
        rows: [
          _time(context, RegistrationBoundary.start, day.start),
          _time(context, RegistrationBoundary.finish, day.finish),
          if (day.awayMinutes > 0)
            TimeRecordCardRow(
              label: context.t(AdminTextKeys.timeRecordDayAway),
              detail: context.t(AdminTextKeys.timeRecordDayAwayText),
              values: [const SizedBox.shrink(), TimeRecordCard.value(_minutes(context, day.awayMinutes), strong: true)],
            ),
          if (day.transportMinutes > 0)
            TimeRecordCardRow(
              label: context.t(AdminTextKeys.timeRecordDayTransport),
              detail: _travelText(context, day),
              values: [const SizedBox.shrink(), TimeRecordCard.value(_travelValue(context, day), strong: true)],
            ),
        ],
      ),
      if (day.pending.isNotEmpty) ...[
        const SizedBox(height: 12),
        TimeRecordNotice(context.t(AdminTextKeys.timeRecordDayPending)),
      ] else if (day.nonWorkReason case final reason?) ...[
        const SizedBox(height: 12),
        TimeRecordNotice(context.t(AdminTextKeys.timeRecordDayNonWork, args: {'reason': reason}), warning: false),
      ],
      if (day.events.isNotEmpty) ...[
        const SizedBox(height: 10),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: () => setState(() => _timeline = !_timeline),
            style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 4), minimumSize: const Size(0, 36)),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 4,
              children: [
                Flexible(
                  child: Text(
                    context.t(_timeline ? AdminTextKeys.timeRecordDayTimelineHide : AdminTextKeys.timeRecordDayTimeline),
                    style: JitanTextStyles.tableCell.copyWith(color: JitanColors.ink, fontWeight: FontWeight.w500),
                  ),
                ),
                Icon(_timeline ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded, size: 18, color: JitanColors.inkMuted),
              ],
            ),
          ),
        ),
        if (_timeline) TimeRecordTimeline(events: day.events),
      ],
    ],
    bottom: TimeRecordNote(context.t(AdminTextKeys.timeRecordDayNote)),
    actions: [
      JitanSecondaryButton(label: context.t(AdminTextKeys.timeRecordDayClose), onPressed: () => Navigator.of(context).pop()),
      if (widget.mayCorrect)
        day.pending.isNotEmpty
            ? JitanPrimaryButton(
                label: context.t(AdminTextKeys.timeRecordDayReview),
                onPressed: () => Navigator.of(context).pop(TimeCorrectionStep.review),
              )
            : JitanPrimaryButton(
                label: context.t(AdminTextKeys.timeRecordDayCorrectTime),
                onPressed: () => Navigator.of(context).pop(TimeCorrectionStep.correct),
              ),
    ],
  );

  /// The start or finish: as registered and as it counts, with how it was
  /// registered, or why it was entered afterwards or corrected.
  TimeRecordCardRow _time(BuildContext context, RegistrationBoundary boundary, TimeRecordTime? time) {
    final label = TimeRecordText.boundary(context, boundary);
    if (time == null) {
      final running = boundary == RegistrationBoundary.finish && day.status == TimeRecordStatus.working;
      return TimeRecordCardRow(
        label: label,
        detail: context.t(running ? AdminTextKeys.timeRecordDayStillWorking : AdminTextKeys.timeRecordDayNotRegistered),
        // Amber only when it is missing; a day not started or still going
        // simply has none yet.
        detailColor: _notYet ? JitanColors.inkMuted : JitanColors.warning,
        values: [TimeRecordCard.value('—', muted: true), TimeRecordCard.value('—', muted: true)],
      );
    }
    final reason = time.reason;
    final detail = [
      TimeRecordText.method(context, time.method),
      if (time.correctedBy != null)
        context.t(AdminTextKeys.timeRecordDayCorrectedBy, args: {'reason': reason ?? ''})
      else if (time.enteredByHand)
        reason == null || reason.isEmpty
            ? context.t(AdminTextKeys.timeRecordDayEnteredAfterwards)
            : context.t(AdminTextKeys.timeRecordDayCorrected, args: {'reason': reason}),
      if (time.correctedBy != null && time.originalLocal != null)
        context.t(AdminTextKeys.timeRecordDayOriginal, args: {'time': time.originalLocal!}),
    ].join('\n');
    return TimeRecordCardRow(
      label: label,
      detail: detail.isEmpty ? null : detail,
      warning: time.locationMayBeFaked ? context.t(AdminTextKeys.timeRecordLocationMayBeFaked) : null,
      values: [TimeRecordCard.value(time.actualLocal), TimeRecordCard.value(time.roundedLocal ?? '—', strong: true)],
    );
  }

  bool get _notYet => day.status == TimeRecordStatus.notStarted || day.status == TimeRecordStatus.working;

  static String _minutes(BuildContext context, int minutes) => context.t(
    AdminTextKeys.timeRecordDayAwayValue,
    args: {'hours': minutes ~/ 60, 'minutes': (minutes % 60).toString().padLeft(2, '0')},
  );

  /// "1 trip · not in worked time" (D46).
  static String _travelText(BuildContext context, TimeRecordDay day) => [
    if (day.trips > 0) context.tPlural(AdminTextKeys.timeRecordDayTrips, day.trips),
    context.t(AdminTextKeys.timeRecordDayNotWorkedTime),
  ].join(' · ');

  /// "6 min · 4 km", as the phone shows a trip (2026-12-21): the time and the
  /// distance, the same for everyone; payroll counts the one that applies to
  /// the group. No distance while a trip's place or route isn't known.
  static String _travelValue(BuildContext context, TimeRecordDay day) {
    final minutes = day.transportMinutes;
    return [
      minutes < 60 ? context.t(AdminTextKeys.timeRecordDayTripMinutes, args: {'minutes': minutes}) : _minutes(context, minutes),
      if (day.distanceMetres > 0 && day.tripsWithoutDistance == 0)
        context.t(AdminTextKeys.reportKilometres, args: {'km': (day.distanceMetres / 1000).round()}),
    ].join(' · ');
  }

  /// The total, and beside it what the day went on, split from it by a thin
  /// line (Figma `1918:2`, product owner 2026-12-21). Too narrow for both
  /// side by side (a phone), the split goes under the total.
  Widget? _head(BuildContext context) {
    final total = _total(context);
    final split = switch (day.breakdown) {
      final b? when b.showsSplit => TimeRecordDaySplit(breakdown: b),
      _ => null,
    };
    if (total == null || split == null) return total ?? split;
    return LayoutBuilder(
      builder: (context, constraints) => constraints.maxWidth < _sideBySideWidth
          ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [total, const SizedBox(height: 20), split])
          : IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  total,
                  const SizedBox(width: 32),
                  const VerticalDivider(width: 1, thickness: 1, color: JitanColors.inputBorder),
                  const SizedBox(width: 32),
                  Expanded(child: split),
                ],
              ),
            ),
    );
  }

  /// Narrower than this, the split goes under the total.
  static const _sideBySideWidth = 480.0;

  /// What counts, large, first (Figma `1914:3`): "Counted so far" while the
  /// day runs, "Counted" once finished, of what was planned; none while it
  /// can't be told (a finish missing, a correction waiting). The server's
  /// numbers.
  Widget? _total(BuildContext context) {
    final finished = day.workedMinutes;
    final minutes = finished ?? day.workedSoFarMinutes;
    if (minutes == null) return null;
    final started = day.start?.roundedLocal ?? day.start?.actualLocal;
    final line = [
      if (day.plannedMinutes case final planned?) context.t(AdminTextKeys.timeRecordDayOfPlanned, args: {'time': _minutes(context, planned)}),
      if (finished == null && started != null) context.t(AdminTextKeys.timeRecordDayStartedAt, args: {'time': started}),
    ].join(' · ');
    final muted = JitanTextStyles.tableCell.copyWith(color: JitanColors.inkMuted);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          context.t(finished == null ? AdminTextKeys.timeRecordDayCountedSoFar : AdminTextKeys.timeRecordDayCounted),
          style: muted.copyWith(fontSize: 13),
        ),
        const SizedBox(height: 4),
        Text(_minutes(context, minutes), style: JitanTextStyles.pageTitle.copyWith(fontSize: 40, letterSpacing: -0.8)),
        if (line.isNotEmpty) ...[const SizedBox(height: 4), Text(line, style: muted)],
      ],
    );
  }
}
