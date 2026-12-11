import 'package:flutter/material.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../l10n/admin_text_keys.dart';
import 'dashboard_card.dart';

/// Today's people (Figma `1646:2`): the first few of everyone scheduled
/// today, who has not started on top, each with where their day stands.
/// "See everyone" opens today in Time records.
class DashboardToday extends StatelessWidget {
  const DashboardToday({super.key, required this.people, required this.onSeeEveryone});

  final List<DashboardPerson> people;
  final VoidCallback onSeeEveryone;

  @override
  Widget build(BuildContext context) => DashboardCard(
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
                  child: Text(context.t(AdminTextKeys.dashboardToday), style: DashboardCard.titleStyle),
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
        if (people.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(28, 4, 28, 12),
            child: Text(context.t(AdminTextKeys.dashboardTodayNobody), style: DashboardCard.noteStyle),
          ),
        for (final person in people) _PersonRow(person),
      ],
    ),
  );
}

class _PersonRow extends StatelessWidget {
  const _PersonRow(this.person);

  final DashboardPerson person;

  String get _name {
    final name = [person.firstName, person.lastName].whereType<String>().where((n) => n.isNotEmpty).join(' ');
    return name.isEmpty ? person.code : name;
  }

  String get _initials {
    final parts = [person.firstName, person.lastName].whereType<String>().where((n) => n.isNotEmpty).toList();
    if (parts.isEmpty) return person.code.characters.take(2).toString().toUpperCase();
    return parts.take(2).map((p) => p.characters.first).join().toUpperCase();
  }

  /// Where the day stands, and its dot: hollow before the start, green
  /// while working, ink once finished.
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
    return Padding(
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
                Text(person.code, maxLines: 1, style: DashboardCard.noteStyle.copyWith(fontSize: 12)),
              ],
            ),
          ),
          const SizedBox(width: 12),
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
      ),
    );
  }
}
