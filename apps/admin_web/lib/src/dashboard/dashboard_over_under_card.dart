import 'package:flutter/material.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../l10n/admin_text_keys.dart';
import 'dashboard_card.dart';
import 'dashboard_fold_header.dart';
import 'dashboard_hairline.dart';
import 'dashboard_person_row.dart';
import 'dashboard_text.dart';

/// Over and under plan (Figma V10.5 `1795:2`): each person's hours
/// registered against planned on the period's days that are over, in two
/// quiet columns: over plan, most first, and under plan, most first. Three
/// of each until See all; a side with nobody is left out. A row opens the
/// person's days.
class DashboardOverUnderCard extends StatefulWidget {
  const DashboardOverUnderCard({
    super.key,
    required this.people,
    required this.folded,
    required this.onFold,
    required this.onOpenPerson,
  });

  /// Most over plan first, most under last, as the server sends them.
  final List<DashboardPeriodPerson> people;
  final bool folded;
  final ValueChanged<bool> onFold;

  /// Opens the person's days in the period, by their code.
  final ValueChanged<String> onOpenPerson;

  /// How many of each side show until See all.
  static const eachSide = 3;

  /// Below this width the columns stack.
  static const _sideBySideFrom = 520.0;

  @override
  State<DashboardOverUnderCard> createState() => _DashboardOverUnderCardState();
}

class _DashboardOverUnderCardState extends State<DashboardOverUnderCard> {
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final over = [for (final p in widget.people) if (p.differenceMinutes > 0) p];
    final under = [for (final p in widget.people.reversed) if (p.differenceMinutes < 0) p];
    final more = over.length > DashboardOverUnderCard.eachSide || under.length > DashboardOverUnderCard.eachSide;
    final header = DashboardFoldHeader(
      title: context.t(AdminTextKeys.dashboardOverUnderTitle),
      note: context.t(AdminTextKeys.dashboardOverUnderNote),
      folded: widget.folded,
      onFold: widget.onFold,
      noteBelow: true,
    );
    final columns = [
      if (over.isNotEmpty) _column(context, AdminTextKeys.dashboardOverPlan, over),
      if (under.isNotEmpty) _column(context, AdminTextKeys.dashboardUnderPlan, under),
    ];
    return DashboardCard(
      padding: const EdgeInsets.fromLTRB(28, 24, 20, 16),
      child: widget.folded
          ? header
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                header,
                const SizedBox(height: 20),
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: LayoutBuilder(
                    builder: (context, constraints) => constraints.maxWidth >= DashboardOverUnderCard._sideBySideFrom
                        ? Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            spacing: 40,
                            children: [for (final column in columns) Expanded(child: column)],
                          )
                        : Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 20, children: columns),
                  ),
                ),
                if (more)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton(
                      onPressed: () => setState(() => _all = !_all),
                      style: TextButton.styleFrom(
                        foregroundColor: JitanColors.inkMuted,
                        padding: const EdgeInsets.symmetric(horizontal: 0),
                        textStyle: DashboardCard.noteStyle.copyWith(fontWeight: FontWeight.w500),
                      ),
                      child: Text(
                        _all
                            ? context.t(AdminTextKeys.dashboardShowFewer)
                            : context.t(AdminTextKeys.dashboardSeeAll, args: {'count': DashboardText.number(widget.people.length)}),
                      ),
                    ),
                  )
                else
                  const SizedBox(height: 8),
              ],
            ),
    );
  }

  /// "+12 h", "−25 min".
  static String _difference(BuildContext context, int minutes) {
    final size = minutes.abs();
    final duration = size >= 60
        ? context.t(AdminTextKeys.dashboardWholeHours, args: {'hours': DashboardText.number((size / 60).round())})
        : DashboardText.duration(context, size);
    return context.t(minutes > 0 ? AdminTextKeys.dashboardOverBy : AdminTextKeys.dashboardUnderBy, args: {'duration': duration});
  }

  Widget _column(BuildContext context, String label, List<DashboardPeriodPerson> people) {
    final shown = _all ? people : people.take(DashboardOverUnderCard.eachSide).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          spacing: 8,
          children: [
            Text(context.t(label), style: DashboardCard.noteStyle.copyWith(fontSize: 12, fontWeight: FontWeight.w500)),
            Text(
              DashboardText.number(people.length),
              style: DashboardCard.noteStyle.copyWith(fontSize: 12, color: JitanColors.ink.withValues(alpha: 0.35)),
            ),
          ],
        ),
        const SizedBox(height: 8),
        for (final person in shown) ...[const DashboardHairline(), _row(context, person)],
        const DashboardHairline(),
      ],
    );
  }

  Widget _row(BuildContext context, DashboardPeriodPerson person) {
    final name = DashboardPersonRow.nameOf(person.firstName, person.lastName, person.code);
    final over = person.differenceMinutes > 0;
    final value = _difference(context, person.differenceMinutes);
    return Semantics(
      button: true,
      label: '$name, $value',
      excludeSemantics: true,
      child: InkWell(
        hoverColor: JitanColors.tableHover,
        onTap: () => widget.onOpenPerson(person.code),
        child: SizedBox(
          height: 42,
          child: Row(
            children: [
              Expanded(
                child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: JitanTextStyles.tableCell),
              ),
              const SizedBox(width: 12),
              Text(
                value,
                maxLines: 1,
                style: JitanTextStyles.tableCell.copyWith(
                  fontWeight: over ? FontWeight.w500 : FontWeight.w400,
                  color: over ? JitanColors.ink : JitanColors.ink.withValues(alpha: 0.55),
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
