import 'package:flutter/material.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../l10n/admin_text_keys.dart';
import 'dashboard_card.dart';
import 'dashboard_hairline.dart';
import 'dashboard_text.dart';

/// By group, or by company (Figma V10.5 `1795:2`): each one's share of its
/// planned hours registered in the period, "1,412 of 1,520 h", on a hairline
/// bar. Someone in several counts in each, and the card says so. Group and
/// Company show only when both have something to compare; there is no
/// overtime, it has no rule (PRODUCT-CLARIFY-OVERTIME).
class DashboardSharesCard extends StatefulWidget {
  const DashboardSharesCard({super.key, required this.groups, required this.companies});

  final List<DashboardShare> groups;
  final List<DashboardShare> companies;

  /// Whether there is anything to show: groups, or more than one company.
  static bool hasAny(Dashboard dashboard) => dashboard.groups.isNotEmpty || dashboard.companies.length > 1;

  @override
  State<DashboardSharesCard> createState() => _DashboardSharesCardState();
}

class _DashboardSharesCardState extends State<DashboardSharesCard> {
  late bool _byCompany = widget.groups.isEmpty;

  @override
  Widget build(BuildContext context) {
    final both = widget.groups.isNotEmpty && widget.companies.length > 1;
    final shares = _byCompany ? widget.companies : widget.groups;
    return DashboardCard(
      padding: const EdgeInsets.fromLTRB(28, 24, 28, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    context.t(_byCompany ? AdminTextKeys.dashboardByCompany : AdminTextKeys.dashboardByGroup),
                    style: DashboardCard.titleStyle,
                  ),
                ),
              ),
              if (both)
                JitanPillSwitch<bool>(
                  options: [
                    (false, context.t(AdminTextKeys.dashboardShareGroup)),
                    (true, context.t(AdminTextKeys.dashboardShareCompany)),
                  ],
                  value: _byCompany,
                  onChanged: (byCompany) => setState(() => _byCompany = byCompany),
                ),
            ],
          ),
          const SizedBox(height: 12),
          for (final share in shares) _row(context, share),
          const SizedBox(height: 8),
          Text(
            context.t(_byCompany ? AdminTextKeys.dashboardShareCompanyNote : AdminTextKeys.dashboardShareGroupNote),
            style: DashboardCard.noteStyle.copyWith(fontSize: 12, color: JitanColors.ink.withValues(alpha: 0.4)),
          ),
        ],
      ),
    );
  }

  static String _hours(int minutes) => DashboardText.number((minutes / 60).round());

  Widget _row(BuildContext context, DashboardShare share) {
    final of = context.t(
      AdminTextKeys.dashboardShareOf,
      args: {'registered': _hours(share.registeredMinutes), 'planned': _hours(share.plannedMinutes)},
    );
    final ratio = share.plannedMinutes == 0 ? null : share.registeredMinutes / share.plannedMinutes;
    final percent = ratio == null ? null : context.t(AdminTextKeys.dashboardPercent, args: {'percent': DashboardText.number((ratio * 100).round())});
    return Semantics(
      label: [share.name, of, ?percent].join(', '),
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 8,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Expanded(
                  child: Text(share.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: JitanTextStyles.tableCell),
                ),
                const SizedBox(width: 8),
                Text(of, style: DashboardCard.noteStyle.copyWith(fontSize: 12, color: JitanColors.ink.withValues(alpha: 0.45))),
                if (percent != null) ...[
                  const SizedBox(width: 8),
                  Text(percent, style: JitanTextStyles.tableCell.copyWith(fontWeight: FontWeight.w500)),
                ],
              ],
            ),
            DashboardShareBar(share: ratio ?? (share.registeredMinutes > 0 ? 1 : 0)),
          ],
        ),
      ),
    );
  }
}
