import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../l10n/admin_text_keys.dart';
import 'dashboard_card.dart';
import 'dashboard_filter_button.dart';
import 'dashboard_fold_header.dart';
import 'dashboard_person_row.dart';
import 'dashboard_tap_row.dart';
import 'dashboard_text.dart';
import 'dashboard_timeline_filter.dart';

/// Today's timeline (Figma V10.3 `1787:2`): everyone scheduled or started
/// today on one time axis, those who need attention first. Each row shows
/// their planned day as a light bar, what they registered in ink and their
/// travel lighter over it, and a vermilion mark at a planned start that
/// passed without a registration. A line marks now. A row opens their day
/// in Time records. Folds to its title; [folded] is kept by the screen.
/// Filters for group, project, place and status narrow the rows (Figma V11);
/// a filter with nothing to choose today is left out.
class DashboardTimelineCard extends StatefulWidget {
  const DashboardTimelineCard({
    super.key,
    required this.people,
    required this.now,
    required this.folded,
    required this.onFold,
    required this.onOpenPerson,
  });

  final List<DashboardPerson> people;
  final DateTime now;
  final bool folded;
  final ValueChanged<bool> onFold;
  final ValueChanged<String> onOpenPerson;

  /// Rows shown before "See all".
  static const foldedRows = 7;

  /// Those who need attention first: not in, late (most first), still
  /// working past their finish, finished early, travelling; then by start.
  static List<DashboardPerson> ordered(List<DashboardPerson> people) {
    int rank(DashboardPerson p) => switch (p) {
      _ when p.startPassed => 0,
      _ when p.minutesLate != null => 1,
      _ when p.pastFinish => 2,
      _ when p.minutesEarly != null => 3,
      _ when p.travellingSince != null => 4,
      _ => 5,
    };
    final indexed = people.indexed.toList()
      ..sort((a, b) {
        final byRank = rank(a.$2).compareTo(rank(b.$2));
        if (byRank != 0) return byRank;
        if (a.$2.minutesLate != null && b.$2.minutesLate != null) return b.$2.minutesLate!.compareTo(a.$2.minutesLate!);
        final byStart = (a.$2.start ?? a.$2.plannedStart ?? '99').compareTo(b.$2.start ?? b.$2.plannedStart ?? '99');
        return byStart != 0 ? byStart : a.$1.compareTo(b.$1);
      });
    return [for (final (_, p) in indexed) p];
  }

  @override
  State<DashboardTimelineCard> createState() => _DashboardTimelineCardState();
}

class _DashboardTimelineCardState extends State<DashboardTimelineCard> {
  bool _all = false;
  DashboardTimelineFilter _filter = const DashboardTimelineFilter();

  static const _statusNames = {
    DashboardDayStatus.notIn: AdminTextKeys.dashboardFocusNotIn,
    DashboardDayStatus.notStarted: AdminTextKeys.dashboardRingNotStarted,
    DashboardDayStatus.working: AdminTextKeys.dashboardRingWorking,
    DashboardDayStatus.travelling: AdminTextKeys.dashboardFocusTravelling,
    DashboardDayStatus.finished: AdminTextKeys.dashboardRingFinished,
  };

  Widget? _filters(BuildContext context) {
    final choices = DashboardTimelineFilter.choicesOf(widget.people);
    List<(String, String)> named(List<String> names) => [for (final n in names) (n, n)];
    void set(DashboardTimelineFilter filter) => setState(() => _filter = filter);
    final buttons = [
      if (choices.groups.isNotEmpty)
        DashboardFilterButton<String>(
          label: context.t(AdminTextKeys.dashboardFilterGroup),
          options: named(choices.groups),
          value: _filter.group,
          onChanged: (v) => set(_filter.withGroup(v)),
        ),
      if (choices.projects.isNotEmpty)
        DashboardFilterButton<String>(
          label: context.t(AdminTextKeys.dashboardFilterProject),
          options: named(choices.projects),
          value: _filter.project,
          onChanged: (v) => set(_filter.withProject(v)),
        ),
      if (choices.places.isNotEmpty)
        DashboardFilterButton<String>(
          label: context.t(AdminTextKeys.dashboardFilterPlace),
          options: named(choices.places),
          value: _filter.place,
          onChanged: (v) => set(_filter.withPlace(v)),
        ),
      if (choices.statuses.length > 1)
        DashboardFilterButton<DashboardDayStatus>(
          label: context.t(AdminTextKeys.dashboardFilterStatus),
          options: [for (final s in choices.statuses) (s, context.t(_statusNames[s]!))],
          value: _filter.status,
          onChanged: (v) => set(_filter.withStatus(v)),
        ),
    ];
    return buttons.isEmpty ? null : Wrap(spacing: 8, runSpacing: 8, children: buttons);
  }

  static const _rowHeight = 46.0;

  @override
  Widget build(BuildContext context) {
    final everyone = DashboardTimelineCard.ordered(widget.people);
    final people = [for (final p in everyone) if (_filter.matches(p)) p];
    final shown = _all ? people : people.take(DashboardTimelineCard.foldedRows).toList();
    final nowMinute = widget.now.hour * 60 + widget.now.minute;
    // The same hours whatever the filters, so the bars don't jump.
    final axis = _Axis.of(everyone, nowMinute);
    final filters = _filters(context);
    final header = DashboardFoldHeader(
      title: context.t(AdminTextKeys.dashboardTimelineTitle),
      note: context.t(AdminTextKeys.dashboardTimelineNote),
      folded: widget.folded,
      onFold: widget.onFold,
    );
    return DashboardCard(
      padding: const EdgeInsets.fromLTRB(24, 20, 16, 20),
      child: widget.folded
          ? header
          : LayoutBuilder(
              builder: (context, constraints) {
                final nameWidth = constraints.maxWidth < 600 ? 120.0 : 210.0;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    header,
                    if (filters != null) ...[const SizedBox(height: 12), filters],
                    const SizedBox(height: 12),
                    if (people.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        child: Text(context.t(AdminTextKeys.dashboardFilterNobody), style: DashboardCard.noteStyle),
                      ),
                    if (people.isNotEmpty)
                    Padding(
                      padding: EdgeInsets.only(left: nameWidth, right: 8),
                      child: SizedBox(
                        height: 20,
                        child: CustomPaint(painter: _AxisPainter(axis: axis, nowMinute: nowMinute, now: _hhmm(nowMinute))),
                      ),
                    ),
                    for (final person in shown)
                      _Row(
                        person: person,
                        axis: axis,
                        nowMinute: nowMinute,
                        nameWidth: nameWidth,
                        height: _rowHeight,
                        onOpen: () => widget.onOpenPerson(person.code),
                      ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: Wrap(
                            spacing: 16,
                            runSpacing: 6,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              _Key(colour: JitanColors.ink, label: context.t(AdminTextKeys.dashboardTimelineRegistered)),
                              _Key(colour: _Colours.travel, label: context.t(AdminTextKeys.dashboardTimelineTravel)),
                              _Key(colour: _Colours.planned, label: context.t(AdminTextKeys.dashboardTimelinePlanned)),
                              _Key(colour: JitanColors.vermilion, label: context.t(AdminTextKeys.dashboardTimelineNoRegistration), tick: true),
                            ],
                          ),
                        ),
                        if (people.length > DashboardTimelineCard.foldedRows)
                          TextButton(
                            onPressed: () => setState(() => _all = !_all),
                            style: TextButton.styleFrom(
                              foregroundColor: JitanColors.inkMuted,
                              padding: const EdgeInsets.symmetric(horizontal: 8),
                              textStyle: DashboardCard.noteStyle.copyWith(fontWeight: FontWeight.w500),
                            ),
                            child: Text(
                              _all
                                  ? context.t(AdminTextKeys.dashboardShowFewer)
                                  : context.t(AdminTextKeys.dashboardSeeAll, args: {'count': DashboardText.number(people.length)}),
                            ),
                          ),
                      ],
                    ),
                  ],
                );
              },
            ),
    );
  }
}

abstract final class _Colours {
  static final travel = JitanColors.ink.withValues(alpha: 0.32);
  static final planned = JitanColors.ink.withValues(alpha: 0.07);
}

String _hhmm(int minute) => '${(minute ~/ 60).toString().padLeft(2, '0')}:${(minute % 60).toString().padLeft(2, '0')}';

/// The hours the timeline spans: whole hours around every plan, every
/// registration and now; 06:00–18:00 when nobody has any.
class _Axis {
  const _Axis(this.from, this.to);

  factory _Axis.of(List<DashboardPerson> people, int nowMinute) {
    final minutes = [
      nowMinute,
      for (final p in people) ...[
        ?DashboardText.minuteOf(p.plannedStart),
        ?DashboardText.minuteOf(p.plannedFinish),
        for (final s in p.segments) ...[?DashboardText.minuteOf(s.from), ?DashboardText.minuteOf(s.to)],
      ],
    ];
    if (minutes.length == 1) minutes.addAll([6 * 60, 18 * 60]);
    final from = minutes.reduce(math.min) ~/ 60 * 60;
    final to = (minutes.reduce(math.max) + 59) ~/ 60 * 60;
    // At least four hours, within the day.
    return _Axis(math.min(from, 20 * 60), math.min(math.max(to, from + 4 * 60), 24 * 60));
  }

  final int from;
  final int to;

  double x(int minute, double width) => width * ((minute - from) / (to - from)).clamp(0.0, 1.0);
}

class _AxisPainter extends CustomPainter {
  _AxisPainter({required this.axis, required this.nowMinute, required this.now});

  final _Axis axis;
  final int nowMinute;
  final String now;

  static final _style = DashboardCard.noteStyle.copyWith(fontSize: 11);

  /// The least room from one hour label to the next.
  static const _minLabelGap = 64.0;

  @override
  void paint(Canvas canvas, Size size) {
    TextPainter text(String s, TextStyle style) =>
        TextPainter(text: TextSpan(text: s, style: style), textDirection: TextDirection.ltr)..layout();
    final nowLabel = text(now, _style.copyWith(fontWeight: FontWeight.w600, color: JitanColors.ink));
    final nowX = axis.x(nowMinute, size.width);
    final nowLeft = (nowX - nowLabel.width / 2).clamp(0.0, math.max(0.0, size.width - nowLabel.width)).toDouble();
    final taken = <(double, double)>[(nowLeft, nowLeft + nowLabel.width)];
    nowLabel.paint(canvas, Offset(nowLeft, 2));
    // Evenly spaced hours with room between them: every hour, or every 2, 3, 4 or 6 on a narrow bar.
    final hours = (axis.to - axis.from) ~/ 60;
    final perHour = size.width / math.max(1, hours);
    final step = [1, 2, 3, 4, 6].firstWhere(
      (s) => s >= (hours > 8 ? 2 : 1) && s * perHour >= _minLabelGap,
      orElse: () => 6,
    );
    for (var m = axis.from; m <= axis.to; m += step * 60) {
      final label = text(_hhmm(m), _style);
      final left = (axis.x(m, size.width) - label.width / 2).clamp(0.0, math.max(0.0, size.width - label.width)).toDouble();
      final right = left + label.width;
      if (taken.any((t) => left < t.$2 + 6 && right > t.$1 - 6)) continue;
      label.paint(canvas, Offset(left, 2));
      taken.add((left, right));
    }
  }

  @override
  bool shouldRepaint(_AxisPainter old) => old.nowMinute != nowMinute || old.axis.from != axis.from || old.axis.to != axis.to;
}

/// One person: name and what their day is, then their bar.
class _Row extends StatelessWidget {
  const _Row({
    required this.person,
    required this.axis,
    required this.nowMinute,
    required this.nameWidth,
    required this.height,
    required this.onOpen,
  });

  final DashboardPerson person;
  final _Axis axis;
  final int nowMinute;
  final double nameWidth;
  final double height;
  final VoidCallback onOpen;

  /// What their day is, in a few words; vermilion when they are not in.
  (String, bool) _note(BuildContext context) {
    final p = person;
    if (p.startPassed) return (context.t(AdminTextKeys.dashboardTimelineNotIn, args: {'plan': p.plannedStart ?? ''}), true);
    if (p.start == null) {
      return p.plannedStart == null
          ? (context.t(AdminTextKeys.dashboardTimelineNotStarted), false)
          : (context.t(AdminTextKeys.dashboardTimelineNotYet, args: {'plan': p.plannedStart!}), false);
    }
    if (p.minutesLate case final late?) {
      return (
        context.t(AdminTextKeys.dashboardTimelineLate, args: {'time': p.start!, 'duration': DashboardText.duration(context, late)}),
        false,
      );
    }
    if (p.travellingSince case final since?) {
      final to = p.segments.lastOrNull?.place;
      return (
        to == null
            ? context.t(AdminTextKeys.dashboardPersonTravelling, args: {'time': since})
            : context.t(AdminTextKeys.dashboardTimelineTravellingTo, args: {'place': to, 'time': since}),
        false,
      );
    }
    final places = <String>[];
    for (final s in p.segments) {
      if (s.kind == DashboardSegmentKind.work && s.place != null && places.lastOrNull != s.place) places.add(s.place!);
    }
    if (places.length > 1) {
      return (context.t(AdminTextKeys.dashboardTimelineThen, args: {'first': places.first, 'last': places.last}), false);
    }
    if (places.length == 1) return (context.t(AdminTextKeys.dashboardTimelineAt, args: {'place': places.single}), false);
    if (p.finish case final finish?) {
      return (context.t(AdminTextKeys.dashboardTimelineDay, args: {'start': p.start!, 'finish': finish}), false);
    }
    return (context.t(AdminTextKeys.dashboardTimelineSince, args: {'time': p.start!}), false);
  }

  @override
  Widget build(BuildContext context) {
    final (note, alert) = _note(context);
    final name = DashboardPersonRow.nameOf(person.firstName, person.lastName, person.code);
    return Semantics(
      button: true,
      label: '$name, $note',
      excludeSemantics: true,
      child: DashboardTapRow(
        onTap: onOpen,
        child: SizedBox(
          height: height,
          child: Row(
            children: [
              SizedBox(
                width: nameWidth,
                child: Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: JitanTextStyles.tableCell.copyWith(fontWeight: FontWeight.w500),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        note,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: DashboardCard.noteStyle.copyWith(fontSize: 12, color: alert ? JitanColors.vermilion : null),
                      ),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: CustomPaint(
                    painter: _BarPainter(person: person, axis: axis, nowMinute: nowMinute),
                    child: const SizedBox.expand(),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BarPainter extends CustomPainter {
  _BarPainter({required this.person, required this.axis, required this.nowMinute});

  final DashboardPerson person;
  final _Axis axis;
  final int nowMinute;

  static const _bar = 10.0;

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2;
    double x(int minute) => axis.x(minute, size.width);
    void bar(int from, int to, Color colour) {
      final left = x(from), right = math.max(x(to), left + 3);
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTRB(left, y - _bar / 2, right, y + _bar / 2), const Radius.circular(_bar / 2)),
        Paint()..color = colour,
      );
    }

    final plannedStart = DashboardText.minuteOf(person.plannedStart);
    final plannedFinish = DashboardText.minuteOf(person.plannedFinish);
    if (plannedStart != null && plannedFinish != null && plannedFinish > plannedStart) {
      bar(plannedStart, plannedFinish, _Colours.planned);
    }
    for (final segment in person.segments) {
      final from = DashboardText.minuteOf(segment.from);
      if (from == null) continue;
      final to = DashboardText.minuteOf(segment.to) ?? nowMinute;
      bar(from, math.max(to, from), segment.kind == DashboardSegmentKind.travel ? _Colours.travel : JitanColors.ink);
    }
    if (person.startPassed && plannedStart != null) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(x(plannedStart), y), width: 2.5, height: 16), const Radius.circular(1)),
        Paint()..color = JitanColors.vermilion,
      );
    }
    // Now, one line down every row.
    canvas.drawLine(
      Offset(x(nowMinute), 0),
      Offset(x(nowMinute), size.height),
      Paint()
        ..color = JitanColors.ink.withValues(alpha: 0.25)
        ..strokeWidth = 1,
    );
  }

  @override
  bool shouldRepaint(_BarPainter old) => old.person != person || old.nowMinute != nowMinute || old.axis.from != axis.from || old.axis.to != axis.to;
}

class _Key extends StatelessWidget {
  const _Key({required this.colour, required this.label, this.tick = false});

  final Color colour;
  final String label;
  final bool tick;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      DecoratedBox(
        decoration: BoxDecoration(color: colour, borderRadius: BorderRadius.circular(tick ? 1 : 3)),
        child: SizedBox(width: tick ? 2.5 : 14, height: tick ? 12 : 8),
      ),
      const SizedBox(width: 6),
      Flexible(child: Text(label, style: DashboardCard.noteStyle.copyWith(fontSize: 12))),
    ],
  );
}
