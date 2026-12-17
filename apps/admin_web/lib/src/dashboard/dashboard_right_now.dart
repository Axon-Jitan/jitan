import 'package:flutter/material.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../l10n/admin_text_keys.dart';
import 'dashboard_card.dart';
import 'dashboard_person_row.dart';
import 'dashboard_ring.dart';
import 'dashboard_text.dart';

/// Today, first on the Dashboard (Figma V10.2 `1782:2`, afternoon
/// `1786:35`): the people scheduled today as a ring, what is not as planned
/// under it, and at the right who needs HR in this part of the day. How
/// today's starts were registered runs along the bottom. Every flag comes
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
        final statusWidth = across ? _statusWidth : constraints.maxWidth - pad * 2;
        final status = _status(context, stacked: statusWidth < DashboardRing.stackedBelow);
        final focus = _Focus(dashboard: dashboard, now: now, onOpenPerson: onOpenPerson, onOpenToday: onOpenToday);
        final strip = _registeredBy(context);
        return Padding(
          padding: EdgeInsets.fromLTRB(pad, 28, pad, 20),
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
              if (strip != null) ...[
                const SizedBox(height: 16),
                const Divider(height: 1, color: JitanColors.inputBorder),
                const SizedBox(height: 14),
                strip,
              ],
            ],
          ),
        );
      },
    ),
  );

  Widget _status(BuildContext context, {required bool stacked}) {
    final people = dashboard.people;
    int count(bool Function(DashboardPerson) test) => people.where(test).length;
    final notIn = count((p) => p.startPassed);
    final exceptions = [
      (AdminTextKeys.dashboardStartedLateCount, count((p) => p.minutesLate != null)),
      (AdminTextKeys.dashboardFinishedEarlyCount, count((p) => p.minutesEarly != null)),
      (AdminTextKeys.dashboardPastFinishCount, count((p) => p.pastFinish)),
    ].where((e) => e.$2 > 0);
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
        DashboardRing(parts: ringParts, caption: context.t(AdminTextKeys.dashboardRingScheduled), stacked: stacked),
        if (notIn > 0) ...[
          const SizedBox(height: 16),
          _Exception(
            text: context.tPlural(AdminTextKeys.dashboardNotIn, notIn),
            alert: true,
            onOpen: onOpenToday,
          ),
        ],
        for (final (key, n) in exceptions) ...[
          const SizedBox(height: 4),
          _Exception(text: context.tPlural(key, n), onOpen: onOpenToday),
        ],
      ],
    );
  }

  /// "Registered by 10 tablet 3 app 1 added afterwards"; `null` before any start.
  Widget? _registeredBy(BuildContext context) {
    final counts = <DashboardRegisteredBy, int>{};
    for (final p in dashboard.people) {
      if (p.registeredBy case final by?) counts[by] = (counts[by] ?? 0) + 1;
    }
    if (counts.isEmpty) return null;
    final names = {
      DashboardRegisteredBy.tablet: AdminTextKeys.dashboardRegisteredTablet,
      DashboardRegisteredBy.app: AdminTextKeys.dashboardRegisteredApp,
      DashboardRegisteredBy.automatic: AdminTextKeys.dashboardRegisteredAutomatic,
      DashboardRegisteredBy.afterwards: AdminTextKeys.dashboardRegisteredAfterwards,
    };
    final value = JitanTextStyles.tableCellStrong;
    final label = JitanTextStyles.tableCell;
    return Wrap(
      spacing: 16,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(context.t(AdminTextKeys.dashboardRegisteredBy), style: DashboardCard.noteStyle.copyWith(fontWeight: FontWeight.w500)),
        for (final MapEntry(key: by, value: name) in names.entries)
          if (counts[by] case final n?)
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(text: DashboardText.number(n), style: value),
                  TextSpan(text: ' ${context.t(name)}', style: label),
                ],
              ),
            ),
      ],
    );
  }
}

/// One line under the ring: what is not as planned today.
class _Exception extends StatelessWidget {
  const _Exception({required this.text, required this.onOpen, this.alert = false});

  final String text;
  final VoidCallback onOpen;
  final bool alert;

  @override
  Widget build(BuildContext context) {
    final colour = alert ? JitanColors.vermilion : JitanColors.ink;
    return Material(
      color: alert ? JitanColors.vermilion.withValues(alpha: 0.07) : Colors.transparent,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        hoverColor: alert ? JitanColors.vermilion.withValues(alpha: 0.05) : JitanColors.tableHover,
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 11, 10, 11),
          child: Row(
            children: [
              DecoratedBox(
                decoration: BoxDecoration(color: alert ? colour : colour.withValues(alpha: 0.5), shape: BoxShape.circle),
                child: const SizedBox.square(dimension: 8),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  text,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: JitanTextStyles.tableCell.copyWith(fontWeight: FontWeight.w500, color: colour),
                ),
              ),
              Icon(Icons.chevron_right, size: 18, color: alert ? colour : JitanColors.disabledText),
            ],
          ),
        ),
      ),
    );
  }
}

/// The right half: who needs HR in this part of the day.
class _Focus extends StatelessWidget {
  const _Focus({required this.dashboard, required this.now, required this.onOpenPerson, required this.onOpenToday});

  final Dashboard dashboard;
  final DateTime now;
  final ValueChanged<String> onOpenPerson;
  final VoidCallback onOpenToday;

  @override
  Widget build(BuildContext context) {
    final people = dashboard.people;
    final nowMinute = now.hour * 60 + now.minute;
    String duration(int minutes) => DashboardText.duration(context, minutes);

    _Row notIn(DashboardPerson p) => (
      person: p,
      note: context.t(AdminTextKeys.dashboardPersonNoRegistration, args: {'plan': p.plannedStart ?? ''}),
      value: switch (DashboardText.minuteOf(p.plannedStart)) {
        final start? when nowMinute > start => duration(nowMinute - start),
        _ => null,
      },
      alert: true,
    );
    _Row late(DashboardPerson p) => (
      person: p,
      note: context.t(AdminTextKeys.dashboardPersonLate, args: {'time': p.start ?? '', 'plan': p.plannedStart ?? ''}),
      value: duration(p.minutesLate!),
      alert: false,
    );
    _Row early(DashboardPerson p) => (
      person: p,
      note: context.t(AdminTextKeys.dashboardPersonEarly, args: {'time': p.finish ?? '', 'plan': p.plannedFinish ?? ''}),
      value: context.t(AdminTextKeys.dashboardEarly, args: {'duration': duration(p.minutesEarly!)}),
      alert: false,
    );
    _Row travelling(DashboardPerson p) => (
      person: p,
      note: context.t(AdminTextKeys.dashboardPersonTravelling, args: {'time': p.travellingSince ?? ''}),
      value: null,
      alert: false,
    );
    _Row pastFinish(DashboardPerson p) => (
      person: p,
      note: context.t(AdminTextKeys.dashboardPersonPastFinish, args: {'time': p.start ?? '', 'plan': p.plannedFinish ?? ''}),
      value: switch (DashboardText.minuteOf(p.plannedFinish)) {
        final finish? when nowMinute > finish => duration(nowMinute - finish),
        _ => null,
      },
      alert: false,
    );

    final notInRows = [for (final p in people.where((p) => p.startPassed)) notIn(p)];
    final lateRows = [for (final p in people.where((p) => p.minutesLate != null)) late(p)]
      ..sort((a, b) => b.person.minutesLate!.compareTo(a.person.minutesLate!));
    final travelRows = [for (final p in people.where((p) => p.travellingSince != null)) travelling(p)];
    final earlyRows = [for (final p in people.where((p) => p.minutesEarly != null)) early(p)];
    final pastRows = [for (final p in people.where((p) => p.pastFinish)) pastFinish(p)];

    final lists = switch (dashboard.dayPart) {
      DashboardDayPart.morning => [
        (AdminTextKeys.dashboardFocusNotIn, AdminTextKeys.dashboardFocusNotInNote, notInRows),
        (AdminTextKeys.dashboardFocusLate, null, lateRows),
      ],
      DashboardDayPart.midday => [
        (AdminTextKeys.dashboardFocusNotIn, AdminTextKeys.dashboardFocusNotInNote, notInRows),
        (AdminTextKeys.dashboardFocusTravelling, null, travelRows),
        (AdminTextKeys.dashboardFocusLate, null, lateRows),
      ],
      DashboardDayPart.afternoon => [
        (AdminTextKeys.dashboardFocusFinishing, AdminTextKeys.dashboardFocusFinishingNote, [...earlyRows, ...travelRows]),
        (AdminTextKeys.dashboardFocusNoRegistration, null, notInRows),
      ],
      DashboardDayPart.evening => [
        (AdminTextKeys.dashboardFocusNotFinished, AdminTextKeys.dashboardFocusNotFinishedNote, pastRows),
        (AdminTextKeys.dashboardFocusNoRegistration, null, notInRows),
      ],
    }.where((l) => l.$3.isNotEmpty).toList();

    if (lists.isEmpty) {
      return Align(
        alignment: Alignment.centerLeft,
        child: Text(
          context.t(people.isEmpty ? AdminTextKeys.dashboardFocusNobody : AdminTextKeys.dashboardFocusCalm),
          style: DashboardCard.noteStyle.copyWith(fontSize: 14),
        ),
      );
    }
    final hidden = lists.fold(0, (sum, l) => sum + (l.$3.length - DashboardRightNow.rowsPerList).clamp(0, l.$3.length));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (i, (title, note, rows)) in lists.indexed) ...[
          Padding(
            padding: EdgeInsets.only(top: i == 0 ? 0 : 12, bottom: 4),
            child: Row(
              children: [
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(context.t(title), style: DashboardCard.titleStyle),
                  ),
                ),
                Text(
                  note == null ? context.tPlural(AdminTextKeys.dashboardFocusToday, rows.length) : context.t(note),
                  style: DashboardCard.noteStyle,
                ),
              ],
            ),
          ),
          for (final row in rows.take(DashboardRightNow.rowsPerList))
            DashboardPersonRow(
              firstName: row.person.firstName,
              lastName: row.person.lastName,
              code: row.person.code,
              note: row.note,
              value: row.value,
              alert: row.alert,
              onOpen: () => onOpenPerson(row.person.code),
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

typedef _Row = ({DashboardPerson person, String note, String? value, bool alert});
