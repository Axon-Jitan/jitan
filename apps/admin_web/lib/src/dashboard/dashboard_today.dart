import 'package:flutter/material.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../l10n/admin_text_keys.dart';
import 'dashboard_card.dart';
import 'dashboard_text.dart';

/// The Dashboard's people (Figma `1646:2`, a longer period `1652:2`): the
/// first few. When the period is today, everyone scheduled today, who has not
/// started on top, each with where their day stands. For any other period,
/// who is furthest under their planned hours, with worked of planned. A row
/// opens that person's days; "See everyone" opens them all.
class DashboardToday extends StatelessWidget {
  const DashboardToday({
    super.key,
    required this.title,
    required this.people,
    this.periodPeople,
    required this.onOpen,
    required this.onSeeEveryone,
  });

  final String title;
  final List<DashboardPerson> people;

  /// The period's list; today's [people] when `null`.
  final List<DashboardPeriodPerson>? periodPeople;

  /// A person's row, by their employee code.
  final ValueChanged<String> onOpen;
  final VoidCallback onSeeEveryone;

  @override
  Widget build(BuildContext context) {
    final period = periodPeople;
    final rows = [
      if (period == null)
        for (final p in people)
          _PersonRow(
            firstName: p.firstName,
            lastName: p.lastName,
            code: p.code,
            trailing: _DayStatus(p),
            onOpen: () => onOpen(p.code),
          )
      else
        for (final p in period)
          _PersonRow(
            firstName: p.firstName,
            lastName: p.lastName,
            code: p.code,
            trailing: Text(
              context.t(
                AdminTextKeys.dashboardPersonHours,
                args: {
                  'worked': DashboardText.hours(context, p.registeredMinutes),
                  'planned': DashboardText.hours(context, p.plannedMinutes),
                },
              ),
              style: DashboardCard.noteStyle.copyWith(color: JitanColors.ink),
            ),
            onOpen: () => onOpen(p.code),
          ),
    ];
    return DashboardCard(
      padding: const EdgeInsets.only(top: 24, bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(28, 0, 20, 8),
            child: Row(
              children: [
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: DashboardCard.titleStyle),
                  ),
                ),
                TextButton(
                  onPressed: onSeeEveryone,
                  style: TextButton.styleFrom(
                    foregroundColor: JitanColors.inkMuted,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    minimumSize: const Size(0, 32),
                    textStyle: DashboardCard.noteStyle,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(context.t(AdminTextKeys.dashboardSeeEveryone)),
                      const SizedBox(width: 4),
                      const Icon(Icons.chevron_right, size: 16),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (rows.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(28, 4, 28, 12),
              child: Text(
                context.t(period == null ? AdminTextKeys.dashboardTodayNobody : AdminTextKeys.dashboardPeriodNobody),
                style: DashboardCard.noteStyle,
              ),
            ),
          ...rows,
        ],
      ),
    );
  }
}

/// A person: initials, name, code, and what the list says about them.
class _PersonRow extends StatelessWidget {
  const _PersonRow({
    required this.firstName,
    required this.lastName,
    required this.code,
    required this.trailing,
    required this.onOpen,
  });

  final String? firstName;
  final String? lastName;
  final String code;
  final Widget trailing;
  final VoidCallback onOpen;

  List<String> get _names => [firstName, lastName].whereType<String>().where((n) => n.isNotEmpty).toList();

  String get _name => _names.isEmpty ? code : _names.join(' ');

  String get _initials => _names.isEmpty
      ? code.characters.take(2).toString().toUpperCase()
      : _names.take(2).map((p) => p.characters.first).join().toUpperCase();

  @override
  Widget build(BuildContext context) => InkWell(
    hoverColor: JitanColors.tableHover,
    onTap: onOpen,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 9),
      child: Row(
        children: [
          ExcludeSemantics(
            child: DecoratedBox(
              decoration: const BoxDecoration(color: JitanColors.inputFill, shape: BoxShape.circle),
              child: SizedBox.square(
                dimension: 32,
                child: Center(child: Text(_initials, style: JitanTextStyles.tableCellStrong.copyWith(fontSize: 11))),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: JitanTextStyles.tableCell.copyWith(fontWeight: FontWeight.w500),
                ),
                const SizedBox(height: 1),
                Text(code, maxLines: 1, style: DashboardCard.noteStyle.copyWith(fontSize: 12)),
              ],
            ),
          ),
          const SizedBox(width: 12),
          trailing,
        ],
      ),
    ),
  );
}

/// Where a person's day stands, after its dot: hollow before the start,
/// green while working, ink once finished.
class _DayStatus extends StatelessWidget {
  const _DayStatus(this.person);

  final DashboardPerson person;

  (String, Color?) _status(BuildContext context) => switch (person.status) {
    DashboardPersonStatus.notStarted => (
      person.plannedStart == null
          ? context.t(AdminTextKeys.dashboardNotStarted)
          : context.t(AdminTextKeys.dashboardPersonStarts, args: {'time': person.plannedStart!}),
      null,
    ),
    DashboardPersonStatus.working => (
      // A day opened by a request waiting for HR has no start yet.
      person.start == null
          ? context.t(AdminTextKeys.dashboardRingWorking)
          : context.t(AdminTextKeys.dashboardPersonSince, args: {'time': person.start!}),
      JitanColors.chartGreen,
    ),
    DashboardPersonStatus.finished => ([person.start, person.finish].whereType<String>().join(' – '), JitanColors.ink),
  };

  @override
  Widget build(BuildContext context) {
    final (status, dot) = _status(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            color: dot,
            shape: BoxShape.circle,
            border: dot == null ? Border.all(color: JitanColors.disabledText, width: 1.5) : null,
          ),
          child: const SizedBox.square(dimension: 7),
        ),
        const SizedBox(width: 7),
        Text(
          status,
          style: DashboardCard.noteStyle.copyWith(color: dot == null ? JitanColors.inkMuted : JitanColors.ink),
        ),
      ],
    );
  }
}
