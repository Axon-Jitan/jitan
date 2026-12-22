import 'package:flutter/material.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../l10n/admin_text_keys.dart';
import 'time_record_text.dart';

/// "View detailed registration timeline" in the day detail (160:94): every
/// registration and correction of the day in time order, including the ones
/// that no longer count (D8: switched off, never deleted). A finish followed
/// by a start is one line, time away, as on the phone (Figma `1914:3`).
class TimeRecordTimeline extends StatelessWidget {
  const TimeRecordTimeline({super.key, required this.events});

  final List<TimeRecordEvent> events;

  @override
  Widget build(BuildContext context) {
    final counting = [
      for (final e in events)
        if (e.active && e.kind == TimeRecordEventKind.registered) e,
    ];
    // Each finish the day went on after: to the start that followed it.
    final backAt = <TimeRecordEvent, TimeRecordEvent>{};
    for (var i = 0; i + 1 < counting.length; i++) {
      if (counting[i].boundary == RegistrationBoundary.finish && counting[i + 1].boundary == RegistrationBoundary.start) {
        backAt[counting[i]] = counting[i + 1];
      }
    }
    final back = backAt.values.toSet();
    final lines = [
      for (final event in events)
        if (!back.contains(event)) event,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, event) in lines.indexed) ...[
          if (i > 0) const Divider(height: 1, color: JitanColors.inputBorder),
          if (backAt[event] case final start?) _away(context, event, start) else _row(context, event),
        ],
      ],
    );
  }

  /// "Time away until 13:53 · 1h 12m", under it how it came about.
  Widget _away(BuildContext context, TimeRecordEvent finish, TimeRecordEvent start) {
    final minutes = _minuteOf(start.atLocal) - _minuteOf(finish.atLocal);
    return _line(
      time: finish.atLocal,
      color: JitanColors.ink,
      title: context.t(
        AdminTextKeys.timeRecordEventAway,
        args: {
          'time': start.atLocal,
          'duration': context.t(
            AdminTextKeys.timeRecordDayAwayValue,
            args: {'hours': minutes ~/ 60, 'minutes': (minutes % 60).toString().padLeft(2, '0')},
          ),
        },
      ),
      detail: context.t(
        AdminTextKeys.timeRecordEventAwayDetail,
        args: {'method': finish.method == null ? '' : TimeRecordText.method(context, finish.method!)},
      ),
      warning: _faked(context, start),
    );
  }

  static int _minuteOf(String hhmm) => int.parse(hhmm.substring(0, 2)) * 60 + int.parse(hhmm.substring(3, 5));

  Widget _row(BuildContext context, TimeRecordEvent event) {
    final replaced = !event.active &&
        (event.kind == TimeRecordEventKind.registered || event.kind == TimeRecordEventKind.corrected);
    final color = event.active ? JitanColors.ink : JitanColors.inkMuted;
    final reason = event.reason;
    return _line(
      time: event.atLocal,
      color: color,
      title: TimeRecordText.event(context, event),
      detail: reason == null || reason.isEmpty ? null : reason,
      replaced: replaced ? context.t(AdminTextKeys.timeRecordEventReplaced) : null,
      warning: _faked(context, event),
    );
  }

  static String? _faked(BuildContext context, TimeRecordEvent event) =>
      event.locationMayBeFaked ? context.t(AdminTextKeys.timeRecordLocationMayBeFaked) : null;

  Widget _line({
    required String time,
    required Color color,
    required String title,
    String? detail,
    String? replaced,
    String? warning,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 56,
            child: Text(time, style: JitanTextStyles.tableCellStrong.copyWith(color: color)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: JitanTextStyles.tableCell.copyWith(color: color)),
                if (detail != null) ...[
                  const SizedBox(height: 2),
                  Text(detail, style: JitanTextStyles.stateMessage.copyWith(fontSize: 12)),
                ],
                if (warning != null) ...[
                  const SizedBox(height: 2),
                  Text(warning, style: JitanTextStyles.stateMessage.copyWith(fontSize: 12, color: JitanColors.warning)),
                ],
              ],
            ),
          ),
          if (replaced != null) ...[
            const SizedBox(width: 12),
            Text(replaced, style: JitanTextStyles.stateMessage.copyWith(fontSize: 12)),
          ],
        ],
      ),
    );
  }
}
