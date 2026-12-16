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

/// Figma `HR / Time records V4 — add time` (`1715:2`) and `— correct time`
/// (`1715:284`), as TIME_ENGINE_ANALYSIS D7: HR types the **actual** start
/// and finish in two normal fields; under each, what the server's rounding
/// makes of it ("Counts as 08:30"). The day's schedule is on top and, on a
/// day with nothing registered ("Add time"), one click fills it in. Only
/// the times HR changed are saved, each as a "… – corrected" row with the
/// reason (D4, D8: the original stays). Save waits for a changed time and a
/// reason.
class CorrectTimeDialog extends StatefulWidget {
  const CorrectTimeDialog({super.key, required this.api, required this.day, required this.companyId});

  final TimeRecordsApi api;
  final TimeRecordDay day;
  final int companyId;

  @override
  State<CorrectTimeDialog> createState() => _CorrectTimeDialogState();
}

class _CorrectTimeDialogState extends State<CorrectTimeDialog> {
  late final _times = {
    for (final boundary in RegistrationBoundary.values)
      boundary: RoundedTimeController(
        preview: (time) => widget.api.previewRounding(widget.companyId, widget.day.employeeId, widget.day.date, boundary, time),
        initial: _side(boundary)?.actualLocal,
        initialRounded: _side(boundary)?.roundedLocal,
      ),
  };
  final _reason = TextEditingController();
  final _timeErrors = <RegistrationBoundary, String>{};
  String? _reasonError;
  MessageFailure? _failure;
  bool _busy = false;
  bool _savedAny = false;

  TimeRecordTime? _side(RegistrationBoundary boundary) =>
      boundary == RegistrationBoundary.start ? widget.day.start : widget.day.finish;

  /// Nothing registered that day: the panel adds a time.
  bool get _adding => widget.day.start == null && widget.day.finish == null;

  bool get _canSave => _times.values.any((t) => t.isChanged) && _reason.text.trim().isNotEmpty;

  @override
  void initState() {
    super.initState();
    for (final time in _times.values) {
      time.addListener(_typed);
    }
    _reason.addListener(_typed);
  }

  void _typed() => setState(() {});

  void _useSchedule(String start, String finish) {
    _times[RegistrationBoundary.start]!.text.text = start;
    _times[RegistrationBoundary.finish]!.text.text = finish;
  }

  @override
  void dispose() {
    for (final time in _times.values) {
      time.dispose();
    }
    _reason.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final changed = [for (final MapEntry(key: b, value: t) in _times.entries) if (t.isChanged) b];
    final reason = _reason.text.trim();
    setState(() {
      _failure = null;
      _timeErrors
        ..clear()
        ..addAll({
          for (final b in changed)
            if (!_times[b]!.isValid) b: AdminTextKeys.timeCorrectTimeInvalid,
        });
      _reasonError = null;
    });
    if (changed.isEmpty || reason.isEmpty || _timeErrors.isNotEmpty) return;

    setState(() => _busy = true);
    for (final boundary in changed) {
      final time = _times[boundary]!;
      try {
        await widget.api.correct(
          widget.companyId,
          widget.day.employeeId,
          widget.day.date,
          CorrectTimeRequest(boundary: boundary, time: time.value, reason: reason),
        );
        time.markSaved();
        _savedAny = true;
      } on ApiClientException catch (e) {
        if (!mounted) return;
        setState(() {
          _busy = false;
          switch (TimeCorrectionFailure.of(e)) {
            case TimeFieldFailure(:final key):
              _timeErrors[boundary] = key;
            case ReasonFieldFailure(:final key):
              _reasonError = key;
            case final MessageFailure message:
              _failure = message;
          }
        });
        return;
      }
    }
    if (mounted) Navigator.of(context).pop(TimeCorrectionOutcome.corrected);
  }

  void _close() => Navigator.of(context).pop(_savedAny ? TimeCorrectionOutcome.partlySaved : null);

  @override
  Widget build(BuildContext context) {
    Widget field(RegistrationBoundary boundary) => Expanded(
      child: TimeCorrectionField(
        label: TimeRecordText.boundary(context, boundary),
        time: _times[boundary]!,
        errorText: switch (_timeErrors[boundary]) {
          final String key => context.t(key),
          null => null,
        },
        enabled: !_busy,
      ),
    );

    final day = widget.day;
    return TimeRecordPopup(
      title: context.t(_adding ? AdminTextKeys.timeCorrectAddTitle : AdminTextKeys.timeCorrectTitle),
      subtitle: '${TimeRecordText.name(widget.day)} · ${TimeRecordText.dayDate(context, widget.day.date)}',
      body: [
        if ((day.plannedStart, day.plannedFinish) case (final start?, final finish?))
          ScheduleHoursLine(
            start: start,
            finish: finish,
            onUse: _adding && !_busy ? () => _useSchedule(start, finish) : null,
          ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [field(RegistrationBoundary.start), const SizedBox(width: 16), field(RegistrationBoundary.finish)],
        ),
        NoRoundingHint(times: _times.values.toList()),
        const SizedBox(height: 16),
        JitanTextField(
          label: context.t(AdminTextKeys.timeCorrectReason),
          controller: _reason,
          hintText: context.t(AdminTextKeys.timeCorrectReasonHint),
          errorText: _reasonError == null ? null : context.t(_reasonError!),
          maxLength: RegisterTimeRequest.maxReasonLength,
        ),
        if (_failure case final failure?) ...[const SizedBox(height: 16), TimeCorrectionMessage(failure: failure)],
      ],
      bottom: TimeRecordNote(context.t(AdminTextKeys.timeCorrectAuditText)),
      actions: [
        JitanSecondaryButton(label: context.t(CommonTextKeys.cancel), onPressed: _busy ? null : _close),
        JitanPrimaryButton(label: context.t(AdminTextKeys.timeCorrectSave), busy: _busy, onPressed: _canSave ? _save : null),
      ],
    );
  }
}
