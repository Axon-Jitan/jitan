import 'package:flutter/material.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../l10n/admin_text_keys.dart';
import '../reports/report_text.dart';
import 'attendance_mark.dart';
import 'time_correction_flow.dart';
import 'time_record_text.dart';

/// Time records grouped by day (Figma `HR / Time records V2 — page`
/// `1565:2`): the column names once, then each day under its heading
/// ("Today · Thursday 12 November", "5 to review") as one white card. A row
/// opens the day, or straight what HR has to do: **Fix** a missing start,
/// finish or registration, **Review** an employee's correction (D31). Rows
/// with nothing to do show a › while hovered. A phone keeps the employee
/// and the status.
///
/// A day still in progress says **Working** (product owner, 2026-10-22).
///
/// Figma `HR / Time records V4 — not started folded` (`1717:2`) and
/// `— opened` (`1717:230`): a day's people who have not started come last,
/// as one quiet line ("29 not started", Show) that opens to their rows, each
/// saying from when ("Not started · from 08:30"). A row without times leaves
/// those columns empty. Likewise (`1719:2`) a day on which many have no
/// registration (a holiday, a day nothing could be sent): "22 with no
/// registration", Show; a few stay rows with their Fix.
///
/// Figma `HR / Time records V5` (`1722:2`, phone `1723:802`): Employee,
/// Counted, Worked and Status; the actual times and the method are in the
/// day's panel. Only a status HR must act on is amber. A day's many rows that
/// finished on time fold into one line too ("30 finished on time", Show), so
/// what is left is what HR should look at.
class TimeRecordsDays extends StatefulWidget {
  const TimeRecordsDays({
    super.key,
    required this.days,
    required this.today,
    required this.actionOf,
    required this.onOpen,
    this.foldNotStarted = true,
  });

  /// In the server's order: newest day first.
  final List<TimeRecordDay> days;
  final DateTime today;

  /// What the row offers: Fix, Review, or `null` (it opens the day).
  final TimeCorrectionStep? Function(TimeRecordDay day) actionOf;
  final ValueChanged<TimeRecordDay> onOpen;

  /// `false` while HR searches or filters on a status: every row that
  /// matches is then shown.
  final bool foldNotStarted;

  /// From this many, a day's "Not started" rows fold into one line.
  static const foldFrom = 2;

  /// From this many, a day's "No registration" rows do: fewer are days HR
  /// fixes one by one.
  static const foldNoRegistrationFrom = 5;

  /// From this many, a day's rows that finished on time do. Fewer are a
  /// small team's day, which HR reads row by row.
  static const foldOnTimeFrom = 5;

  @override
  State<TimeRecordsDays> createState() => _TimeRecordsDaysState();
}

class _TimeRecordsDaysState extends State<TimeRecordsDays> {
  /// The folded lines HR opened.
  final _opened = <(DateTime, _FoldKind)>{};

  /// What folds, in the order the lines come, each from how many rows.
  static const _folding = {
    _FoldKind.onTime: TimeRecordsDays.foldOnTimeFrom,
    _FoldKind.notStarted: TimeRecordsDays.foldFrom,
    _FoldKind.noRegistration: TimeRecordsDays.foldNoRegistrationFrom,
  };

  /// As Figma `1722:2` (265 / 170 / 170, the status and the action in the rest).
  static const _flex = [265, 170, 170, 385, 90];
  static const _flexPhone = [190, 150, 60];

  static const _radius = Radius.circular(16);

  @override
  Widget build(BuildContext context) {
    final groups = <DateTime, List<TimeRecordDay>>{};
    for (final day in widget.days) {
      groups.putIfAbsent(day.date, () => []).add(day);
    }
    final items = <Object>[];
    for (final MapEntry(key: date, value: rows) in groups.entries) {
      items.add((date, rows));
      int count(_FoldKind kind) => rows.where(kind.has).length;
      final folded = [
        if (widget.foldNotStarted)
          for (final MapEntry(key: kind, value: from) in _folding.entries)
            if (count(kind) >= from) kind,
      ];
      final shown = <Object>[
        for (final day in rows) if (!folded.any((kind) => kind.has(day))) day,
        for (final kind in folded) ...[
          (date: date, kind: kind, count: count(kind)),
          if (_opened.contains((date, kind))) ...rows.where(kind.has),
        ],
      ];
      for (final (i, item) in shown.indexed) {
        final first = i == 0, last = i == shown.length - 1;
        items.add(switch (item) {
          final TimeRecordDay day => _Row(day, first: first, last: last),
          (:final DateTime date, :final _FoldKind kind, :final int count) => _Fold(
            date,
            kind,
            count,
            open: _opened.contains((date, kind)),
            first: first,
            last: last,
          ),
          _ => item,
        });
      }
    }
    return SliverLayoutBuilder(
      builder: (context, constraints) {
        final phone = constraints.crossAxisExtent < JitanDimensions.phoneBreakpoint;
        return SliverList.builder(
          itemCount: items.length + 1,
          itemBuilder: (context, i) => switch (i == 0 ? null : items[i - 1]) {
            null => _columns(context, phone),
            (final DateTime date, final List<TimeRecordDay> rows) => _heading(context, date, rows, first: i == 1),
            final _Row row => _row(context, row, phone),
            final _Fold fold => _fold(context, fold, phone),
            _ => const SizedBox.shrink(),
          },
        );
      },
    );
  }

  Widget _cells(List<Widget> cells, bool phone) {
    final flex = phone ? _flexPhone : _flex;
    return Row(
      children: [
        for (final (i, cell) in cells.indexed)
          Expanded(flex: flex[i], child: Align(alignment: i == cells.length - 1 ? Alignment.centerRight : Alignment.centerLeft, child: cell)),
      ],
    );
  }

  Widget _columns(BuildContext context, bool phone) {
    final style = JitanTextStyles.tableCell.copyWith(fontSize: 13, color: JitanColors.inkMuted, fontWeight: FontWeight.w500);
    Text label(String key) => Text(context.t(key), maxLines: 1, overflow: TextOverflow.ellipsis, style: style);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
      child: _cells([
        label(AdminTextKeys.timeRecordsColumnEmployee),
        if (!phone) ...[
          label(AdminTextKeys.timeRecordsColumnRounded),
          label(AdminTextKeys.timeRecordsColumnWorked),
        ],
        label(AdminTextKeys.timeRecordsColumnStatus),
        const SizedBox.shrink(),
      ], phone),
    );
  }

  Widget _heading(BuildContext context, DateTime date, List<TimeRecordDay> rows, {required bool first}) {
    final (label, dateText) = TimeRecordText.dayHeading(context, date, widget.today);
    return Padding(
      padding: EdgeInsets.fromLTRB(4, first ? 18 : 26, 4, 10),
      child: LayoutBuilder(
        builder: (context, constraints) => Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          spacing: 8,
          children: [
            Text(label, style: JitanTextStyles.tableCellStrong.copyWith(fontSize: 15)),
            Expanded(
              child: Text(
                dateText,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: JitanTextStyles.tableCell.copyWith(fontSize: 15, color: JitanColors.inkMuted),
              ),
            ),
            // At the right end, at most half the line on a narrow screen.
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: constraints.maxWidth / 2),
              child: Text(
                TimeRecordText.daySummary(context, rows),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.end,
                style: JitanTextStyles.tableCell.copyWith(fontSize: 13, color: JitanColors.inkMuted),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _row(BuildContext context, _Row row, bool phone) {
    final day = row.day;
    final action = widget.actionOf(day);
    final muted = JitanTextStyles.tableCell.copyWith(color: JitanColors.inkMuted);
    final open = day.status == TimeRecordStatus.working;
    // Nothing registered: the time columns stay empty (no row of dashes).
    final none = day.start == null && day.finish == null;
    final status = switch (day.plannedStart) {
      final String from when day.status == TimeRecordStatus.notStarted => context.t(
        AdminTextKeys.timeRecordsStatusNotStartedFrom,
        args: {'time': from},
      ),
      _ => TimeRecordText.status(context, day.status),
    };
    Text text(String value, TextStyle style) => Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: style);
    final cells = [
      text(TimeRecordText.name(day), JitanTextStyles.tableCellStrong),
      if (!phone) ...[
        text(none ? '' : TimeRecordText.range(day.start?.roundedLocal, day.finish?.roundedLocal, open: open), JitanTextStyles.tableCell),
        // What the day counts as, once it is finished.
        text(day.workedMinutes == null ? '' : ReportText.hours(context, day.workedMinutes!), muted),
      ],
      Row(
        spacing: 8,
        children: [
          Flexible(child: TimeRecordText.statusLabel(status, day.status)),
          // On time needs no mark: only what HR should notice.
          if (!phone)
            if (day.attendance case final attendance? when attendance != DayAttendance.onTime) AttendanceMark(attendance: attendance),
        ],
      ),
      if (action == null)
        const SizedBox.shrink()
      else
        text(
          context.t(action == TimeCorrectionStep.review ? AdminTextKeys.timeRecordsReview : AdminTextKeys.timeRecordsFix),
          JitanTextStyles.tableCellStrong.copyWith(color: JitanColors.vermilion),
        ),
    ];
    return _line(
      first: row.first,
      last: row.last,
      onTap: () => widget.onOpen(day),
      hoverChevron: action == null,
      child: _cells(cells, phone),
    );
  }

  /// "30 finished on time", "29 not started" or "22 with no registration",
  /// and Show or Hide: one line for everyone of the day it stands for.
  Widget _fold(BuildContext context, _Fold fold, bool phone) {
    final quiet = JitanTextStyles.tableCellStrong.copyWith(color: JitanColors.inkMuted);
    return _line(
      first: fold.first,
      last: fold.last,
      onTap: () => setState(() => fold.open ? _opened.remove((fold.date, fold.kind)) : _opened.add((fold.date, fold.kind))),
      child: Semantics(
        button: true,
        expanded: fold.open,
        child: Row(
          children: [
            Expanded(
              child: Text(
                context.t(
                  switch (fold.kind) {
                    _FoldKind.onTime => AdminTextKeys.timeRecordsFoldOnTime,
                    _FoldKind.notStarted => AdminTextKeys.timeRecordsSummaryNotStarted,
                    _FoldKind.noRegistration => AdminTextKeys.timeRecordsFoldNoRegistration,
                  },
                  args: {'n': fold.count},
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: quiet,
              ),
            ),
            Text(context.t(fold.open ? AdminTextKeys.timeRecordsNotStartedHide : AdminTextKeys.timeRecordsNotStartedShow), style: quiet),
          ],
        ),
      ),
    );
  }

  /// One line of a day's white card, rounded at the card's ends.
  Widget _line({required bool first, required bool last, required VoidCallback onTap, required Widget child, bool hoverChevron = false}) {
    final radius = BorderRadius.only(
      topLeft: first ? _radius : Radius.zero,
      topRight: first ? _radius : Radius.zero,
      bottomLeft: last ? _radius : Radius.zero,
      bottomRight: last ? _radius : Radius.zero,
    );
    return ClipRRect(
      borderRadius: radius,
      child: ColoredBox(
        color: JitanColors.surface,
        child: JitanTappableRow(
          onTap: onTap,
          hoverChevron: hoverChevron,
          child: Column(
            children: [
              if (!first)
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 20),
                  child: Divider(height: 1, thickness: 1, color: JitanColors.cardBorder),
                ),
              SizedBox(
                height: 48,
                child: Padding(padding: const EdgeInsets.symmetric(horizontal: 20), child: child),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The rows of a day that can stand as one line.
enum _FoldKind {
  onTime,
  notStarted,
  noRegistration;

  /// Whether [day] is one of them. Finished on time is what the server said:
  /// a late day, one left early or one without a schedule stays a row.
  bool has(TimeRecordDay day) => switch (this) {
    onTime => day.status == TimeRecordStatus.complete && day.attendance == DayAttendance.onTime,
    notStarted => day.status == TimeRecordStatus.notStarted,
    noRegistration => day.status == TimeRecordStatus.noRegistration,
  };
}

/// The line that stands for a day's people of one [kind].
class _Fold {
  const _Fold(this.date, this.kind, this.count, {required this.open, required this.first, required this.last});

  final DateTime date;
  final _FoldKind kind;
  final int count;
  final bool open;
  final bool first;
  final bool last;
}

class _Row {
  const _Row(this.day, {required this.first, required this.last});

  final TimeRecordDay day;
  final bool first;
  final bool last;
}
