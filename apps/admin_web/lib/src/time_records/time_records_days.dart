import 'package:flutter/material.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../l10n/admin_text_keys.dart';
import 'sliver_clip_bottom.dart';
import 'time_correction_flow.dart';
import 'time_record_column.dart';
import 'time_record_column_cells.dart';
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
///
/// Figma `HR / Time records V6 — five employees a day` (`1743:2`; product
/// owner, 2026-12-16): every day shows the same number of people,
/// [TimeRecordsDays.shownPerDay], so no day shrinks to one name. Those HR
/// must act on come first, then those working or finished with something to
/// notice, then on time, not started and no registration. One line stands
/// for the others and says what they are ("25 more not started", Show); a
/// day with that many people or fewer shows everyone.
///
/// Figma `HR / Time records V7b` (`1766:2`; product owner, 2026-12-17): each
/// day's date comes first, then its white card with a thin border; the
/// column names are the grey top band of the first card only, never
/// repeated. A click on a day's date (⌄ / ›) folds or opens that day.
///
/// Figma `HR / Time records V7c` (`1771:568`; product owner, 2026-12-17):
/// while HR scrolls, the date of the day at the top stays there with the
/// column names under it and a soft shadow; the rows pass beneath, and the
/// next day's date takes its place when it arrives.
///
/// Figma `HR / Time records V8` (`1807:2`, `1807:1251`; product owner,
/// 2026-12-18): HR chooses the [columns] in Customise; Employee is always
/// there. A phone keeps the employee and the status whatever is chosen.
class TimeRecordsDays extends StatefulWidget {
  const TimeRecordsDays({
    super.key,
    required this.days,
    required this.today,
    required this.actionOf,
    required this.onOpen,
    this.foldNotStarted = true,
    this.columns = const [TimeRecordColumn.counted, TimeRecordColumn.worked, TimeRecordColumn.status],
    this.companies = const {},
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

  /// The columns after Employee, in the table's order.
  final List<TimeRecordColumn> columns;

  /// The names of the companies the page knows, for the Company column.
  final Map<int, String> companies;

  /// How many people every day shows before the line for the others.
  static const shownPerDay = 5;

  @override
  State<TimeRecordsDays> createState() => _TimeRecordsDaysState();
}

class _TimeRecordsDaysState extends State<TimeRecordsDays> {
  /// The days whose line for the others HR opened.
  final _opened = <DateTime>{};

  /// The days HR folded from their date.
  final _folded = <DateTime>{};

  /// As Figma `1722:2`: Employee 265, each column its own width, the action 90.
  static const _flexEmployee = 265, _flexAction = 90;
  static const _flexPhone = [190, 150, 60];

  /// The narrowest Employee and the action stay while the columns between
  /// them slide sideways.
  static const _minEmployee = 200.0, _minAction = 72.0;

  List<int> get _flex => [_flexEmployee, for (final column in widget.columns) column.flex, _flexAction];
  List<double> get _minWidths => [_minEmployee, for (final column in widget.columns) column.minWidth, _minAction];

  /// Every row and the column names slide together (product owner, 2026-12-18).
  final _side = JitanSideScrollController();

  @override
  void dispose() {
    _side.dispose();
    super.dispose();
  }

  static const _radius = Radius.circular(16);

  @override
  Widget build(BuildContext context) {
    final groups = <DateTime, List<TimeRecordDay>>{};
    for (final day in widget.days) {
      groups.putIfAbsent(day.date, () => []).add(day);
    }
    final days = <_DayItems>[];
    var titles = true;
    for (final MapEntry(key: date, value: rows) in groups.entries) {
      final items = <Object>[];
      final folded = _folded.contains(date);
      // The column names head the first open day's card only.
      final band = !folded && titles;
      if (!folded) titles = false;
      days.add((date: date, rows: rows, band: band, folded: folded, items: items));
      if (folded) continue;
      final shown = <Object>[...rows];
      if (widget.foldNotStarted && rows.length > TimeRecordsDays.shownPerDay) {
        // What HR must act on first, then the rest that says something, then
        // the quiet kinds; each part keeps the server's order.
        final ordered = [
          for (final day in rows) if (_FoldKind.of(day) == null && widget.actionOf(day) != null) day,
          for (final day in rows) if (_FoldKind.of(day) == null && widget.actionOf(day) == null) day,
          for (final kind in _FoldKind.values) ...rows.where(kind.has),
        ];
        final others = ordered.sublist(TimeRecordsDays.shownPerDay);
        final kinds = {for (final day in others) _FoldKind.of(day)};
        shown
          ..clear()
          ..addAll(ordered.take(TimeRecordsDays.shownPerDay))
          ..add((date: date, kind: kinds.length == 1 ? kinds.single : null, count: others.length))
          ..addAll(_opened.contains(date) ? others : const []);
      }
      for (final (i, item) in shown.indexed) {
        // Under the band the first line has no line above it, nor rounded corners.
        final first = i == 0, last = i == shown.length - 1, roundTop = first && !band;
        items.add(switch (item) {
          final TimeRecordDay day => _Row(day, first: first, last: last, roundTop: roundTop),
          (:final DateTime date, :final _FoldKind? kind, :final int count) => _Fold(
            date,
            kind,
            count,
            open: _opened.contains(date),
            first: first,
            last: last,
            roundTop: roundTop,
          ),
          _ => item,
        });
      }
    }
    final scaler = MediaQuery.textScalerOf(context);
    return SliverLayoutBuilder(
      builder: (context, constraints) {
        final phone = constraints.crossAxisExtent < JitanDimensions.phoneBreakpoint;
        return SliverMainAxisGroup(
          slivers: [
            for (final (i, day) in days.indexed)
              SliverClipBottom(
                sliver: SliverMainAxisGroup(
                  slivers: [
                    SliverPersistentHeader(
                      pinned: true,
                      delegate: _DayHeader(
                        key: day.date,
                        headingHeight: _headingHeight(scaler, first: i == 0),
                        heading: _heading(context, day.date, day.rows, first: i == 0),
                        titles: day.folded ? null : _columns(context, phone),
                        titlesAtRest: day.band,
                      ),
                    ),
                    SliverList.builder(
                      itemCount: day.items.length,
                      itemBuilder: (context, j) => switch (day.items[j]) {
                        final _Row row => _row(context, row, phone),
                        final _Fold fold => _fold(context, fold, phone),
                        _ => const SizedBox.shrink(),
                      },
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }

  /// The date line's height: its space above, its padding, and its text.
  static double _headingHeight(TextScaler scaler, {required bool first}) =>
      (first ? 8 : 16) + 20 + scaler.scale(15) * 1.45;

  /// A line's cells. More columns than fit: Employee and the action stay,
  /// the columns between keep their width and slide sideways together.
  Widget _cells(List<Widget> cells, bool phone, {Color background = JitanColors.surface}) {
    final alignments = [for (var i = 0; i < cells.length; i++) i == cells.length - 1 ? Alignment.centerRight : Alignment.centerLeft];
    if (phone) {
      return Row(
        children: [
          for (final (i, cell) in cells.indexed)
            Expanded(flex: _flexPhone[i], child: ClipRect(child: Align(alignment: alignments[i], child: cell))),
        ],
      );
    }
    return JitanSideScrollGestures(
      controller: _side,
      child: JitanSideScrollRow(
        controller: _side,
        cells: cells,
        flexes: _flex,
        minWidths: _minWidths,
        alignments: alignments,
        pinnedLast: 1,
        background: background,
      ),
    );
  }

  Widget _columns(BuildContext context, bool phone) {
    final style = JitanTextStyles.tableCell.copyWith(fontSize: 13, color: JitanColors.ink, fontWeight: FontWeight.w500);
    Text label(String text) => Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: style);
    return CustomPaint(
      foregroundPainter: const _CardEdge(top: true, bottom: false),
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(top: _radius),
        child: ColoredBox(
          color: JitanColors.tableHeader,
          child: Column(
            children: [
              SizedBox(
                height: 44,
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: _cells([
                          label(context.t(AdminTextKeys.timeRecordsColumnEmployee)),
                          if (phone)
                            label(context.t(AdminTextKeys.timeRecordsColumnStatus))
                          else
                            for (final column in widget.columns) label(TimeRecordColumnCells.title(context, column)),
                          const SizedBox.shrink(),
                        ], phone, background: JitanColors.tableHeader),
                      ),
                    ),
                    // How far the columns have slid; only while they slide.
                    if (!phone)
                      Positioned(left: 20, right: 20, bottom: 3, child: JitanSideScrollBar(controller: _side)),
                  ],
                ),
              ),
              const Divider(height: 1, thickness: 1, color: JitanColors.inputBorder),
            ],
          ),
        ),
      ),
    );
  }

  Widget _heading(BuildContext context, DateTime date, List<TimeRecordDay> rows, {required bool first}) {
    final (label, dateText) = TimeRecordText.dayHeading(context, date, widget.today);
    final folded = _folded.contains(date);
    return Padding(
      padding: EdgeInsets.fromLTRB(0, first ? 8 : 16, 0, 0),
      child: Semantics(
        button: true,
        expanded: !folded,
        label: context.t(folded ? AdminTextKeys.timeRecordsDayOpen : AdminTextKeys.timeRecordsDayFold, args: {'day': dateText}),
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          hoverColor: Colors.transparent,
          onTap: () => setState(() => folded ? _folded.remove(date) : _folded.add(date)),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(2, 10, 4, 10),
            child: LayoutBuilder(
        builder: (context, constraints) => Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          spacing: 8,
          children: [
            Icon(folded ? Icons.chevron_right : Icons.keyboard_arrow_down, size: 18, color: JitanColors.inkMuted),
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
          ),
        ),
      ),
    );
  }

  Widget _row(BuildContext context, _Row row, bool phone) {
    final day = row.day;
    final action = widget.actionOf(day);
    Text text(String value, TextStyle style) => Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: style);
    final cells = [
      text(TimeRecordText.name(day), JitanTextStyles.tableCellStrong),
      if (phone)
        TimeRecordColumnCells.phoneStatus(context, day)
      else
        for (final column in widget.columns) TimeRecordColumnCells.cell(context, column, day, widget.companies),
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
      roundTop: row.roundTop,
      last: row.last,
      onTap: () => widget.onOpen(day),
      hoverChevron: action == null,
      child: _cells(cells, phone),
    );
  }

  /// "26 more finished on time", "25 more not started", "20 more with no
  /// registration", or "12 more" when they are not all alike; and Show or
  /// Hide: one line for everyone of the day beyond the first few.
  Widget _fold(BuildContext context, _Fold fold, bool phone) {
    final quiet = JitanTextStyles.tableCellStrong.copyWith(color: JitanColors.inkMuted);
    return _line(
      first: fold.first,
      roundTop: fold.roundTop,
      last: fold.last,
      onTap: () => setState(() => fold.open ? _opened.remove(fold.date) : _opened.add(fold.date)),
      child: Semantics(
        button: true,
        expanded: fold.open,
        child: Row(
          children: [
            Expanded(
              child: Text(
                context.t(
                  switch (fold.kind) {
                    _FoldKind.onTime => AdminTextKeys.timeRecordsMoreOnTime,
                    _FoldKind.notStarted => AdminTextKeys.timeRecordsMoreNotStarted,
                    _FoldKind.noRegistration => AdminTextKeys.timeRecordsMoreNoRegistration,
                    null => AdminTextKeys.timeRecordsMore,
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
  Widget _line({
    required bool first,
    required bool roundTop,
    required bool last,
    required VoidCallback onTap,
    required Widget child,
    bool hoverChevron = false,
  }) {
    final radius = BorderRadius.only(
      topLeft: roundTop ? _radius : Radius.zero,
      topRight: roundTop ? _radius : Radius.zero,
      bottomLeft: last ? _radius : Radius.zero,
      bottomRight: last ? _radius : Radius.zero,
    );
    return CustomPaint(
      foregroundPainter: _CardEdge(top: roundTop, bottom: last),
      child: ClipRRect(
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
    ),
    );
  }
}

/// The column names' band, at the top of the first open day's card.
/// A day's date, its rows to show, and whether its card carries the column names.
typedef _DayItems = ({DateTime date, List<TimeRecordDay> rows, bool band, bool folded, List<Object> items});

/// A day's date as a header that stays at the top while its rows pass. The
/// first open day's card begins with the column names ([titlesAtRest]); on
/// the other days they show under the date only while it is pinned, so they
/// are never repeated down the page.
class _DayHeader extends SliverPersistentHeaderDelegate {
  const _DayHeader({
    required this.key,
    required this.headingHeight,
    required this.heading,
    required this.titles,
    required this.titlesAtRest,
  });

  final DateTime key;
  final double headingHeight;
  final Widget heading;

  /// The column names; `null` for a folded day.
  final Widget? titles;
  final bool titlesAtRest;

  static const _titlesHeight = 45.0;

  double get _extent => headingHeight + (titlesAtRest ? _titlesHeight : 0);

  @override
  double get minExtent => _extent;

  @override
  double get maxExtent => _extent;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    final pinned = shrinkOffset > 0 || overlapsContent;
    final titles = this.titles;
    final band = titles != null && (titlesAtRest || pinned);
    return OverflowBox(
      alignment: Alignment.topCenter,
      minHeight: 0,
      maxHeight: double.infinity,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ColoredBox(
            color: JitanColors.warmWhite,
            child: SizedBox(height: headingHeight, child: Align(alignment: Alignment.bottomCenter, child: heading)),
          ),
          if (band)
            DecoratedBox(
              // A soft shadow while rows pass beneath it.
              decoration: BoxDecoration(
                borderRadius: const BorderRadius.vertical(top: _TimeRecordsDaysState._radius),
                boxShadow: [
                  if (pinned) BoxShadow(color: JitanColors.ink.withValues(alpha: 0.08), blurRadius: 10, offset: const Offset(0, 3)),
                ],
              ),
              child: titles,
            ),
        ],
      ),
    );
  }

  @override
  bool shouldRebuild(_DayHeader old) => true;
}

/// The thin border of a day's card, drawn piece by piece as the card is made
/// of lines: the sides always, the rounded top on its first line, the
/// rounded bottom on its last.
class _CardEdge extends CustomPainter {
  const _CardEdge({required this.top, required this.bottom});

  final bool top;
  final bool bottom;

  static const _r = 16.0;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = JitanColors.inputBorder
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final l = 0.5, r = size.width - 0.5, t = 0.5, b = size.height - 0.5;
    final path = Path();
    if (top) {
      path
        ..moveTo(l, bottom ? b - _r : b)
        ..lineTo(l, t + _r)
        ..arcToPoint(Offset(l + _r, t), radius: const Radius.circular(_r))
        ..lineTo(r - _r, t)
        ..arcToPoint(Offset(r, t + _r), radius: const Radius.circular(_r))
        ..lineTo(r, bottom ? b - _r : b);
    } else {
      path
        ..moveTo(l, b - (bottom ? _r : 0))
        ..lineTo(l, 0)
        ..moveTo(r, 0)
        ..lineTo(r, bottom ? b - _r : b);
    }
    if (bottom) {
      path
        ..moveTo(r, b - _r)
        ..arcToPoint(Offset(r - _r, b), radius: const Radius.circular(_r))
        ..lineTo(l + _r, b)
        ..arcToPoint(Offset(l, b - _r), radius: const Radius.circular(_r));
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_CardEdge old) => old.top != top || old.bottom != bottom;
}

/// The quiet rows of a day, which come after the others.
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

  /// The kind [day] is, or `null` for a row that says something of its own.
  static _FoldKind? of(TimeRecordDay day) => values.where((kind) => kind.has(day)).firstOrNull;
}

/// The line that stands for the rest of a day's people: all of one [kind],
/// or `null` when they differ.
class _Fold {
  const _Fold(this.date, this.kind, this.count, {required this.open, required this.first, required this.last, required this.roundTop});

  final DateTime date;
  final _FoldKind? kind;
  final int count;
  final bool open;
  final bool first;
  final bool last;
  final bool roundTop;
}

class _Row {
  const _Row(this.day, {required this.first, required this.last, required this.roundTop});

  final TimeRecordDay day;

  /// The day's first line: no line above it.
  final bool first;
  final bool last;

  /// The top of the card (no band above it): rounded.
  final bool roundTop;
}
