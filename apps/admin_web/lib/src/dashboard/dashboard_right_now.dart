import 'package:flutter/material.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../l10n/admin_text_keys.dart';
import 'dashboard_card.dart';
import 'dashboard_person_row.dart';
import 'dashboard_ring.dart';
import 'dashboard_text.dart';

/// Today, first on the Dashboard (Figma V10.3 `1787:2`): the people
/// scheduled today as a ring, and beside it who needs HR in this part of the
/// day, each list titled with its count. Under the ring only what is not as
/// planned and not in those lists. Where people are and how today's starts
/// were registered run along the bottom in one quiet line. Every flag comes
/// from the server; this card only picks the lists for [Dashboard.dayPart].
class DashboardRightNow extends StatelessWidget {
  const DashboardRightNow({
    super.key,
    required this.dashboard,
    required this.now,
    required this.ringParts,
    required this.onOpenToday,
    required this.onOpenPerson,
  });

  final Dashboard dashboard;
  final DateTime now;
  final List<RingPart> ringParts;

  /// Today's Time records.
  final VoidCallback onOpenToday;

  /// Someone's day today in Time records.
  final ValueChanged<String> onOpenPerson;

  /// From this width the two halves sit side by side.
  static const _acrossFrom = 820.0;
  static const _statusWidth = 400.0;

  /// Rows each list shows; the rest are in Time records.
  static const rowsPerList = 4;

  @override
  Widget build(BuildContext context) => DashboardCard(
    child: LayoutBuilder(
      builder: (context, constraints) {
        final across = constraints.maxWidth >= _acrossFrom;
        final pad = across ? 32.0 : 24.0;
        final lists = _lists(dashboard);
        final statusWidth = across ? _statusWidth : constraints.maxWidth - pad * 2;
        final status = _status(context, lists, stacked: statusWidth < DashboardRing.stackedBelow, fill: across);
        final focus = _Focus(lists: lists, dashboard: dashboard, now: now, onOpenPerson: onOpenPerson, onOpenToday: onOpenToday);
        final footer = _footer(context);
        return Padding(
          padding: EdgeInsets.fromLTRB(pad, 28, pad, 22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (across)
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(width: _statusWidth, child: status),
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 32),
                        child: VerticalDivider(width: 1, color: JitanColors.inputBorder),
                      ),
                      Expanded(child: focus),
                    ],
                  ),
                )
              else ...[
                status,
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 20),
                  child: Divider(height: 1, color: JitanColors.inputBorder),
                ),
                focus,
              ],
              if (footer != null) ...[const SizedBox(height: 20), footer],
            ],
          ),
        );
      },
    ),
  );

  /// The lists on the right for this part of the day.
  static List<_List> _lists(Dashboard dashboard) {
    final people = dashboard.people;
    List<DashboardPerson> where(bool Function(DashboardPerson) test) => people.where(test).toList();
    final notIn = where((p) => p.startPassed);
    final late = where((p) => p.minutesLate != null)..sort((a, b) => b.minutesLate!.compareTo(a.minutesLate!));
    final travelling = where((p) => p.travellingSince != null);
    final early = where((p) => p.minutesEarly != null);
    final past = where((p) => p.pastFinish);
    return switch (dashboard.dayPart) {
      DashboardDayPart.morning => [
        (title: AdminTextKeys.dashboardFocusNotIn, people: notIn, kind: _Kind.notIn),
        (title: AdminTextKeys.dashboardFocusLate, people: late, kind: _Kind.late),
      ],
      DashboardDayPart.midday => [
        (title: AdminTextKeys.dashboardFocusNotIn, people: notIn, kind: _Kind.notIn),
        (title: AdminTextKeys.dashboardFocusTravelling, people: travelling, kind: _Kind.travelling),
        (title: AdminTextKeys.dashboardFocusLate, people: late, kind: _Kind.late),
      ],
      DashboardDayPart.afternoon => [
        (title: AdminTextKeys.dashboardFocusFinishing, people: [...early, ...travelling], kind: _Kind.finishing),
        (title: AdminTextKeys.dashboardFocusNoRegistration, people: notIn, kind: _Kind.notIn),
      ],
      DashboardDayPart.evening => [
        (title: AdminTextKeys.dashboardFocusNotFinished, people: past, kind: _Kind.pastFinish),
        (title: AdminTextKeys.dashboardFocusNoRegistration, people: notIn, kind: _Kind.notIn),
      ],
    };
  }

  Widget _status(BuildContext context, List<_List> lists, {required bool stacked, required bool fill}) {
    final people = dashboard.people;
    int count(bool Function(DashboardPerson) test) => people.where(test).length;
    final listed = {for (final l in lists) l.kind};
    // What is not as planned and has no list of its own now.
    final exceptions = [
      if (!listed.contains(_Kind.late)) (AdminTextKeys.dashboardStartedLateCount, count((p) => p.minutesLate != null)),
      if (!listed.contains(_Kind.finishing)) (AdminTextKeys.dashboardFinishedEarlyCount, count((p) => p.minutesEarly != null)),
      if (!listed.contains(_Kind.pastFinish)) (AdminTextKeys.dashboardPastFinishCount, count((p) => p.pastFinish)),
    ].where((e) => e.$2 > 0);
    final ring = DashboardRing(parts: ringParts, caption: context.t(AdminTextKeys.dashboardRingScheduled), stacked: stacked);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              child: Semantics(
                header: true,
                child: Text(context.t(AdminTextKeys.dashboardToday), style: DashboardCard.titleStyle),
              ),
            ),
            const DecoratedBox(
              decoration: BoxDecoration(color: JitanColors.ink, shape: BoxShape.circle),
              child: SizedBox.square(dimension: 6),
            ),
            const SizedBox(width: 6),
            Text(context.t(AdminTextKeys.dashboardLive), style: DashboardCard.noteStyle.copyWith(fontWeight: FontWeight.w500)),
          ],
        ),
        const SizedBox(height: 16),
        // Beside the lists, the ring sits in the middle of the room left.
        if (fill) Expanded(child: Center(child: ring)) else ring,
        for (final (key, n) in exceptions) ...[
          const SizedBox(height: 4),
          _Exception(text: context.tPlural(key, n), onOpen: onOpenToday),
        ],
      ],
    );
  }

  /// "Where 8 at Workshop 2 travelling · Registered by 10 tablet 3 app";
  /// `null` before any start.
  Widget? _footer(BuildContext context) {
    final places = <String, int>{};
    var travelling = 0;
    for (final p in dashboard.people.where((p) => p.status == DashboardPersonStatus.working)) {
      if (p.travellingSince != null) {
        travelling++;
      } else if (p.place case final place?) {
        places[place] = (places[place] ?? 0) + 1;
      }
    }
    final byPlace = places.entries.toList()
      ..sort((a, b) => b.value != a.value ? b.value.compareTo(a.value) : a.key.compareTo(b.key));

    final counts = <DashboardRegisteredBy, int>{};
    for (final p in dashboard.people) {
      if (p.registeredBy case final by?) counts[by] = (counts[by] ?? 0) + 1;
    }
    const names = {
      DashboardRegisteredBy.tablet: AdminTextKeys.dashboardRegisteredTablet,
      DashboardRegisteredBy.app: AdminTextKeys.dashboardRegisteredApp,
      DashboardRegisteredBy.automatic: AdminTextKeys.dashboardRegisteredAutomatic,
      DashboardRegisteredBy.afterwards: AdminTextKeys.dashboardRegisteredAfterwards,
    };
    final where = [
      for (final MapEntry(key: place, value: n) in byPlace) (n, context.t(AdminTextKeys.dashboardWhereAt, args: {'place': place})),
      if (travelling > 0) (travelling, context.t(AdminTextKeys.dashboardWhereTravelling)),
    ];
    final by = [
      for (final MapEntry(key: method, value: name) in names.entries)
        if (counts[method] case final n?) (n, context.t(name)),
    ];
    if (where.isEmpty && by.isEmpty) return null;
    Widget group(String label, List<(int, String)> items) => Wrap(
      spacing: 12,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(label, style: _footerLabel),
        for (final (n, text) in items)
          Text.rich(
            TextSpan(
              children: [
                TextSpan(text: DashboardText.number(n), style: _footerValue),
                TextSpan(text: ' $text', style: _footerLabel),
              ],
            ),
          ),
      ],
    );
    return Wrap(
      spacing: 40,
      runSpacing: 6,
      children: [
        if (where.isNotEmpty) group(context.t(AdminTextKeys.dashboardWhere), where),
        if (by.isNotEmpty) group(context.t(AdminTextKeys.dashboardRegisteredBy), by),
      ],
    );
  }

  static final _footerLabel = DashboardCard.noteStyle.copyWith(fontSize: 12);
  static final _footerValue = DashboardCard.noteStyle.copyWith(fontSize: 12, fontWeight: FontWeight.w600, color: JitanColors.ink);
}

/// What a list on the right holds.
enum _Kind { notIn, late, travelling, finishing, pastFinish }

typedef _List = ({String title, List<DashboardPerson> people, _Kind kind});

/// One quiet line under the ring: what is not as planned today and has no
/// list of its own now.
class _Exception extends StatelessWidget {
  const _Exception({required this.text, required this.onOpen});

  final String text;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(12),
    hoverColor: JitanColors.tableHover,
    onTap: onOpen,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
      child: Row(
        children: [
          DecoratedBox(
            decoration: BoxDecoration(color: JitanColors.ink.withValues(alpha: 0.5), shape: BoxShape.circle),
            child: const SizedBox.square(dimension: 8),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: JitanTextStyles.tableCell.copyWith(fontWeight: FontWeight.w500),
            ),
          ),
          const Icon(Icons.chevron_right, size: 18, color: JitanColors.disabledText),
        ],
      ),
    ),
  );
}

/// The right half: who needs HR in this part of the day.
class _Focus extends StatelessWidget {
  const _Focus({
    required this.lists,
    required this.dashboard,
    required this.now,
    required this.onOpenPerson,
    required this.onOpenToday,
  });

  final List<_List> lists;
  final Dashboard dashboard;
  final DateTime now;
  final ValueChanged<String> onOpenPerson;
  final VoidCallback onOpenToday;

  @override
  Widget build(BuildContext context) {
    final nowMinute = now.hour * 60 + now.minute;
    String duration(int minutes) => DashboardText.duration(context, minutes);
    String? since(String? hhmm) => switch (DashboardText.minuteOf(hhmm)) {
      final at? when nowMinute > at => duration(nowMinute - at),
      _ => null,
    };
    String travelling(DashboardPerson p) =>
        context.t(AdminTextKeys.dashboardPersonTravelling, args: {'time': p.travellingSince ?? ''});

    (String, String?) row(DashboardPerson p, _Kind kind) => switch (kind) {
      _Kind.notIn => (
        context.t(AdminTextKeys.dashboardPersonNoRegistration, args: {'plan': p.plannedStart ?? ''}),
        since(p.plannedStart),
      ),
      _Kind.late => (
        context.t(AdminTextKeys.dashboardPersonLate, args: {'time': p.start ?? '', 'plan': p.plannedStart ?? ''}),
        duration(p.minutesLate!),
      ),
      _Kind.travelling => (travelling(p), null),
      _Kind.finishing when p.minutesEarly != null => (
        context.t(AdminTextKeys.dashboardPersonEarly, args: {'time': p.finish ?? '', 'plan': p.plannedFinish ?? ''}),
        context.t(AdminTextKeys.dashboardEarly, args: {'duration': duration(p.minutesEarly!)}),
      ),
      _Kind.finishing => (travelling(p), null),
      _Kind.pastFinish => (
        context.t(AdminTextKeys.dashboardPersonPastFinish, args: {'time': p.start ?? '', 'plan': p.plannedFinish ?? ''}),
        since(p.plannedFinish),
      ),
    };

    final shown = lists.where((l) => l.people.isNotEmpty).toList();
    if (shown.isEmpty) {
      return Align(
        alignment: Alignment.centerLeft,
        child: Text(
          context.t(dashboard.people.isEmpty ? AdminTextKeys.dashboardFocusNobody : AdminTextKeys.dashboardFocusCalm),
          style: DashboardCard.noteStyle.copyWith(fontSize: 14),
        ),
      );
    }
    final hidden = shown.fold(0, (sum, l) => sum + (l.people.length - DashboardRightNow.rowsPerList).clamp(0, l.people.length));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (i, list) in shown.indexed) ...[
          Padding(
            padding: EdgeInsets.only(top: i == 0 ? 0 : 14, bottom: 4),
            child: Semantics(
              header: true,
              child: Row(
                children: [
                  Text(context.t(list.title), style: DashboardCard.titleStyle),
                  const SizedBox(width: 8),
                  // Who is not in is the one count in vermilion.
                  Text(
                    DashboardText.number(list.people.length),
                    style: list.kind == _Kind.notIn
                        ? JitanTextStyles.tableCellStrong.copyWith(color: JitanColors.vermilion)
                        : DashboardCard.noteStyle.copyWith(fontWeight: FontWeight.w500),
                  ),
                ],
              ),
            ),
          ),
          for (final person in list.people.take(DashboardRightNow.rowsPerList))
            Builder(
              builder: (context) {
                final (note, value) = row(person, list.kind);
                return DashboardPersonRow(
                  firstName: person.firstName,
                  lastName: person.lastName,
                  code: person.code,
                  note: note,
                  value: value,
                  onOpen: () => onOpenPerson(person.code),
                );
              },
            ),
        ],
        if (hidden > 0)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: onOpenToday,
              style: TextButton.styleFrom(
                foregroundColor: JitanColors.inkMuted,
                padding: EdgeInsets.zero,
                textStyle: DashboardCard.noteStyle,
              ),
              child: Text(context.t(AdminTextKeys.dashboardFocusSeeAll)),
            ),
          ),
      ],
    );
  }
}
