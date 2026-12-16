import 'package:flutter/material.dart';
import 'package:jitan_api_client/jitan_api_client.dart';
import 'package:jitan_core/jitan_core.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../l10n/admin_text_keys.dart';
import 'rounded_time_controller.dart';
import 'time_correction_failure.dart';
import 'time_correction_fields.dart';
import 'time_correction_outcome.dart';
import 'time_record_card.dart';
import 'time_record_popup.dart';
import 'time_record_text.dart';

/// Figma `HR / Time records V4 — missing finish, add it` (`1718:2`, "Not a
/// work day" `1718:291`), also for a missing start: HR adds the missing time
/// (rounded by the server, shown under the field before saving) or marks the
/// day not a work day. Start and Finish are the fields of Correct time; the
/// time that is registered is locked, and on "Not a work day" both are, so
/// nothing moves between the two. The schedule is on top, and one click
/// uses its time for the missing one. Save waits for the time and a reason.
/// The reason is typed: the ERD keeps it as text
/// (`tblTimeReg.timeRegComment`) and has no list of reasons.
class ResolveMissingDialog extends StatefulWidget {
  const ResolveMissingDialog({super.key, required this.api, required this.day, required this.companyId});

  final TimeRecordsApi api;
  /// A day with [TimeRecordStatus.missingStart] or
  /// [TimeRecordStatus.missingFinish].
  final TimeRecordDay day;
  final int companyId;

  @override
  State<ResolveMissingDialog> createState() => _ResolveMissingDialogState();
}

class _ResolveMissingDialogState extends State<ResolveMissingDialog> {
  late final RegistrationBoundary _missing = widget.day.status == TimeRecordStatus.missingStart
      ? RegistrationBoundary.start
      : RegistrationBoundary.finish;
  late final _time = RoundedTimeController(
    preview: (time) => widget.api.previewRounding(widget.companyId, widget.day.employeeId, widget.day.date, _missing, time),
  );
  final _reason = TextEditingController();
  bool _nonWork = false;
  String? _timeError;
  String? _reasonError;
  MessageFailure? _failure;
  bool _busy = false;

  bool get _finishMissing => _missing == RegistrationBoundary.finish;

  bool get _canSave => _reason.text.trim().isNotEmpty && (_nonWork || _time.value.isNotEmpty);

  @override
  void initState() {
    super.initState();
    _time.addListener(_typed);
    _reason.addListener(_typed);
  }

  void _typed() => setState(() {});

  @override
  void dispose() {
    _time.dispose();
    _reason.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final reason = _reason.text.trim();
    setState(() {
      _failure = null;
      _timeError = !_nonWork && !_time.isValid ? AdminTextKeys.timeCorrectTimeInvalid : null;
      _reasonError = null;
    });
    if (_timeError != null || reason.isEmpty) return;

    setState(() => _busy = true);
    final day = widget.day;
    try {
      if (_nonWork) {
        await widget.api.markNonWork(widget.companyId, day.employeeId, day.date, reason);
      } else {
        await widget.api.correct(
          widget.companyId,
          day.employeeId,
          day.date,
          CorrectTimeRequest(boundary: _missing, time: _time.value, reason: reason),
        );
      }
      if (!mounted) return;
      Navigator.of(context).pop(
        _nonWork
            ? TimeCorrectionOutcome.nonWork
            : (_finishMissing ? TimeCorrectionOutcome.resolvedFinish : TimeCorrectionOutcome.resolvedStart),
      );
    } on ApiClientException catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        switch (TimeCorrectionFailure.of(e)) {
          case TimeFieldFailure(:final key):
            _timeError = key;
          case ReasonFieldFailure(:final key):
            _reasonError = key;
          case final MessageFailure message:
            _failure = message;
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final day = widget.day;
    Widget field(RegistrationBoundary boundary) {
      final label = TimeRecordText.boundary(context, boundary);
      final registered = boundary == RegistrationBoundary.start ? day.start : day.finish;
      return Expanded(
        child: switch ((_nonWork, boundary == _missing)) {
          (true, _) => LockedTimeField(
            label: label,
            value: registered?.actualLocal,
            note: registered == null ? null : context.t(AdminTextKeys.timeResolveWontCount),
          ),
          (false, true) => TimeCorrectionField(
            label: label,
            time: _time,
            errorText: _timeError == null ? null : context.t(_timeError!),
            enabled: !_busy,
          ),
          (false, false) => LockedTimeField(
            label: label,
            value: registered?.actualLocal,
            note: switch (registered?.roundedLocal) {
              final String rounded => context.t(AdminTextKeys.timeCorrectCountsAs, args: {'time': rounded}),
              null => null,
            },
          ),
        },
      );
    }

    final planned = _finishMissing ? day.plannedFinish : day.plannedStart;
    return TimeRecordPopup(
      title: context.t(_finishMissing ? AdminTextKeys.timeResolveFinishTitle : AdminTextKeys.timeResolveStartTitle),
      subtitle: '${TimeRecordText.name(day)} · ${TimeRecordText.dayDate(context, day.date)}',
      body: [
        JitanSegmentedSwitch<bool>(
          options: [
            (false, context.t(_finishMissing ? AdminTextKeys.timeResolveSetFinish : AdminTextKeys.timeResolveSetStart)),
            (true, context.t(AdminTextKeys.timeResolveNonWork)),
          ],
          value: _nonWork,
          onChanged: _busy ? null : (nonWork) => setState(() => _nonWork = nonWork),
        ),
        const SizedBox(height: 16),
        if ((day.plannedStart, day.plannedFinish) case (final start?, final finish?))
          ScheduleHoursLine(
            start: start,
            finish: finish,
            useLabel: context.t(AdminTextKeys.timeResolveUseTime, args: {'time': planned ?? ''}),
            onUse: _nonWork || _busy || planned == null ? null : () => _time.text.text = planned,
          ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [field(RegistrationBoundary.start), const SizedBox(width: 16), field(RegistrationBoundary.finish)],
        ),
        if (_nonWork) ...[
          const SizedBox(height: 12),
          TimeRecordNotice(
            context.t(_finishMissing ? AdminTextKeys.timeResolveNonWorkFinishNote : AdminTextKeys.timeResolveNonWorkStartNote),
          ),
        ] else
          NoRoundingHint(times: [_time]),
        const SizedBox(height: 16),
        JitanTextField(
          label: context.t(AdminTextKeys.timeResolveReason),
          controller: _reason,
          hintText: context.t(AdminTextKeys.timeCorrectReasonHint),
          errorText: _reasonError == null ? null : context.t(_reasonError!),
          maxLength: RegisterTimeRequest.maxReasonLength,
        ),
        if (_failure case final failure?) ...[const SizedBox(height: 16), TimeCorrectionMessage(failure: failure)],
      ],
      bottom: TimeRecordNote(context.t(AdminTextKeys.timeResolveHistory)),
      actions: [
        JitanSecondaryButton(label: context.t(CommonTextKeys.cancel), onPressed: _busy ? null : () => Navigator.of(context).pop()),
        JitanPrimaryButton(
          label: context.t(_nonWork ? AdminTextKeys.timeResolveConfirmNonWork : AdminTextKeys.timeCorrectSave),
          busy: _busy,
          onPressed: _canSave ? _save : null,
        ),
      ],
    );
  }
}
