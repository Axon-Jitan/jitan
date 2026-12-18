import 'package:flutter/material.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../l10n/admin_text_keys.dart';
import 'dashboard_card.dart';
import 'dashboard_hairline.dart';
import 'dashboard_text.dart';

/// Around the company (Figma V11 `1799:2`): how things are now, whatever
/// the period: people, places and tablets, and visitors where there are
/// any. Each tablet says its scans today and when it last checked in; the
/// server keeps that in memory only (GAP-09), so after a restart it is not
/// known until the tablet checks in again, and then nothing is said.
class DashboardCompanyCard extends StatelessWidget {
  const DashboardCompanyCard({super.key, required this.dashboard, required this.now});

  final Dashboard dashboard;

  /// Today, to say when a tablet was last seen.
  final DateTime now;

  /// Below this width the columns stack.
  static const _columnsFrom = 560.0;

  @override
  Widget build(BuildContext context) {
    final d = dashboard;
    String n(int value) => DashboardText.number(value);
    final columns = [
      _Column(title: context.t(AdminTextKeys.dashboardCompanyPeople), rows: [
        (context.t(AdminTextKeys.dashboardCompanyEmployees), null, n(d.employees)),
        (context.t(AdminTextKeys.dashboardCompanySetUp), null, n(d.employeesSetUp)),
        if (d.inactiveEmployees > 0) (context.t(AdminTextKeys.dashboardCompanyInactive), null, n(d.inactiveEmployees)),
      ]),
      _Column(title: context.t(AdminTextKeys.dashboardCompanyPlaces), rows: [
        (context.t(AdminTextKeys.dashboardCompanyWorkplaces), null, n(d.workplaces)),
        (context.t(AdminTextKeys.dashboardCompanyProjectLocations), null, n(d.projectLocations)),
        for (final tablet in d.tablets)
          (
            tablet.name,
            _seen(context, tablet.lastSeen),
            tablet.scansToday == 0
                ? context.t(AdminTextKeys.dashboardTabletNoScans)
                : context.tPlural(AdminTextKeys.dashboardTabletScans, tablet.scansToday),
          ),
      ]),
      if (d.visitors case final visitors?)
        _Column(title: context.t(AdminTextKeys.dashboardCompanyVisitors), rows: [
          (context.t(AdminTextKeys.dashboardVisitorsInside), null, n(visitors.inside)),
          (context.t(AdminTextKeys.dashboardVisitorsToday), null, n(visitors.today)),
        ]),
    ];
    return DashboardCard(
      padding: const EdgeInsets.fromLTRB(28, 24, 28, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(context.t(AdminTextKeys.dashboardCompanyTitle), style: DashboardCard.titleStyle),
          ),
          const SizedBox(height: 4),
          Text(context.t(AdminTextKeys.dashboardCompanyNote), style: DashboardCard.noteStyle),
          const SizedBox(height: 20),
          LayoutBuilder(
            builder: (context, constraints) => constraints.maxWidth >= _columnsFrom
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 32,
                    children: [for (final c in columns) Expanded(child: c)],
                  )
                : Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 24, children: columns),
          ),
        ],
      ),
    );
  }

  /// "Seen 08:38" today, "Seen Tue 15 Dec" before; `null` when not known.
  String? _seen(BuildContext context, DateTime? lastSeen) {
    if (lastSeen == null) return null;
    final local = lastSeen.toLocal();
    final today = local.year == now.year && local.month == now.month && local.day == now.day;
    return context.t(
      AdminTextKeys.dashboardTabletSeen,
      args: {
        'when': today ? DashboardText.clock(local) : DashboardText.shortDate(context, local),
      },
    );
  }
}

/// One column: a quiet title, then rows of a name (with a note under it)
/// and its value, between hairlines.
class _Column extends StatelessWidget {
  const _Column({required this.title, required this.rows});

  final String title;
  final List<(String, String?, String)> rows;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(title, style: DashboardCard.noteStyle.copyWith(fontSize: 12, fontWeight: FontWeight.w500)),
      const SizedBox(height: 8),
      for (final (name, note, value) in rows) ...[
        const DashboardHairline(),
        Semantics(
          label: [name, ?note, value].join(', '),
          excludeSemantics: true,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 40),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: JitanTextStyles.tableCell),
                        if (note != null)
                          Text(
                            note,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: DashboardCard.noteStyle.copyWith(fontSize: 12, color: JitanColors.ink.withValues(alpha: 0.45)),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    value,
                    style: JitanTextStyles.tableCell.copyWith(
                      fontWeight: FontWeight.w500,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
      const DashboardHairline(),
    ],
  );
}
