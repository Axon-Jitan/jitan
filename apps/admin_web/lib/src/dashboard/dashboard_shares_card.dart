import 'package:flutter/material.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../l10n/admin_text_keys.dart';
import 'dashboard_card.dart';
import 'dashboard_text.dart';

/// By group, or by company (Figma V10.3 `1787:459`): each one's hours
/// registered of planned in the period, with a bar. Someone in several
/// counts in each, and the card says so. Group and Company show only when
/// both have something to compare; there is no overtime, it has no rule
/// (PRODUCT-CLARIFY-OVERTIME).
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
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(
              context.t(_byCompany ? AdminTextKeys.dashboardByCompany : AdminTextKeys.dashboardByGroup),
              style: DashboardCard.titleStyle,
            ),
          ),
          if (both) ...[
            const SizedBox(height: 12),
            Row(
              spacing: 16,
              children: [
                _Tab(label: context.t(AdminTextKeys.dashboardShareGroup), selected: !_byCompany, onTap: () => setState(() => _byCompany = false)),
                _Tab(label: context.t(AdminTextKeys.dashboardShareCompany), selected: _byCompany, onTap: () => setState(() => _byCompany = true)),
              ],
            ),
          ],
          const SizedBox(height: 8),
          for (final share in shares) _row(context, share),
          const SizedBox(height: 14),
          Text(
            context.t(_byCompany ? AdminTextKeys.dashboardShareCompanyNote : AdminTextKeys.dashboardShareGroupNote),
            style: DashboardCard.noteStyle.copyWith(fontSize: 12),
          ),
        ],
      ),
    );
  }

  static String _hours(BuildContext context, int minutes) =>
      context.t(AdminTextKeys.dashboardWholeHours, args: {'hours': DashboardText.number((minutes / 60).round())});

  Widget _row(BuildContext context, DashboardShare share) {
    final of = context.t(
      AdminTextKeys.dashboardShareOf,
      args: {'registered': _hours(context, share.registeredMinutes), 'planned': _hours(context, share.plannedMinutes)},
    );
    final filled = share.plannedMinutes == 0
        ? (share.registeredMinutes > 0 ? 1.0 : 0.0)
        : (share.registeredMinutes / share.plannedMinutes).clamp(0.0, 1.0);
    return Semantics(
      label: '${share.name}, $of',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.only(top: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    share.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: JitanTextStyles.tableCell.copyWith(fontWeight: FontWeight.w500),
                  ),
                ),
                const SizedBox(width: 12),
                Text(of, style: DashboardCard.noteStyle),
              ],
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: SizedBox(
                height: 8,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ColoredBox(color: JitanColors.ink.withValues(alpha: 0.07)),
                    FractionallySizedBox(
                      alignment: Alignment.centerLeft,
                      widthFactor: filled,
                      child: const ColoredBox(color: JitanColors.ink),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Group or Company: underlined when chosen.
class _Tab extends StatelessWidget {
  const _Tab({required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(4),
      child: IntrinsicWidth(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Text(
                label,
                style: JitanTextStyles.tableCell.copyWith(
                  fontSize: 13,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                  color: selected ? JitanColors.ink : JitanColors.inkMuted,
                ),
              ),
            ),
            ColoredBox(color: selected ? JitanColors.ink : Colors.transparent, child: const SizedBox(height: 2)),
          ],
        ),
      ),
    ),
  );
}
