import 'package:flutter/material.dart';
import 'package:jitan_core/jitan_core.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../l10n/admin_text_keys.dart';
import 'company_text.dart';

/// The companies table (Figma `1666:2`): a row opens the company; its
/// employees open their Employees. Only the exception is marked: an inactive
/// company is greyed and tagged; the one just added is lit up.
class CompaniesTable extends StatelessWidget {
  const CompaniesTable({
    super.key,
    required this.companies,
    required this.now,
    required this.onOpen,
    required this.onEmployees,
    this.fresh,
  });

  final List<CompanySummary> companies;

  /// Reference time for "Last updated"; injected for deterministic tests.
  final DateTime now;
  final ValueChanged<CompanySummary> onOpen;
  final ValueChanged<CompanySummary> onEmployees;

  /// The company just added.
  final int? fresh;

  /// Column widths proportional to Figma (660/240/220).
  static const _flexCompany = 660;
  static const _flexEmployees = 240;
  static const _flexLastUpdated = 220;

  @override
  Widget build(BuildContext context) {
    final t = TranslationScope.of(context);
    return JitanSliverTable(
      onRowTap: (i) => onOpen(companies[i]),
      hoverChevron: true,
      divided: true,
      minWidth: 620,
      rowColor: (i) => companies[i].id == fresh ? JitanColors.successSurface : null,
      columns: [
        JitanTableColumn(label: t.t(AdminTextKeys.companyColumnName), flex: _flexCompany),
        JitanTableColumn(label: t.t(AdminTextKeys.companyColumnEmployees), flex: _flexEmployees),
        JitanTableColumn(
          label: t.t(AdminTextKeys.companyColumnLastUpdated),
          flex: _flexLastUpdated,
          align: JitanColumnAlign.end,
          // Room for the "›" of the row under the pointer; the heading stays in line with the values.
          endInset: 18,
        ),
      ],
      rowCount: companies.length,
      cells: (i) => _cells(context, companies[i]),
    );
  }

  List<Widget> _cells(BuildContext context, CompanySummary company) {
    final faded = !company.isActive;
    final updated = company.lastUpdatedAt;
    return [
      Row(
        children: [
          JitanInitials(JitanInitials.lettersOf(company.name), faded: faded),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              company.name,
              style: JitanTextStyles.tableCellStrong.copyWith(
                color: faded ? JitanColors.disabledText : JitanColors.ink,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (faded) ...[
            const SizedBox(width: 10),
            DecoratedBox(
              decoration: BoxDecoration(color: JitanColors.inputFill, borderRadius: BorderRadius.circular(6)),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                child: Text(
                  context.t(CommonTextKeys.statusInactive),
                  style: JitanTextStyles.tableCell.copyWith(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: JitanColors.inkMuted,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
      company.employeeCount == 0
          ? Text(
              context.t(AdminTextKeys.companyNoEmployees),
              style: JitanTextStyles.tableCell.copyWith(color: JitanColors.disabledText),
            )
          : _EmployeesLink(company: company, faded: faded, onTap: () => onEmployees(company)),
      Tooltip(
        message: updated == null ? '' : CompanyText.updatedExactly(context, updated),
        waitDuration: const Duration(milliseconds: 300),
        child: Text(
          CompanyText.updated(context, company, now),
          style: JitanTextStyles.tableCell.copyWith(
            fontSize: 13,
            color: faded ? JitanColors.disabledText : JitanColors.inkMuted,
          ),
        ),
      ),
    ];
  }
}

/// "22 employees", which opens them; its arrow shows on the row under the
/// pointer (always where rows do not say, e.g. a touch screen).
class _EmployeesLink extends StatelessWidget {
  const _EmployeesLink({required this.company, required this.faded, required this.onTap});

  final CompanySummary company;
  final bool faded;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: InkWell(
      borderRadius: BorderRadius.circular(6),
      onTap: onTap,
      child: Padding(
        // No padding at the sides: it starts where "No employees yet" starts.
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 6,
          children: [
            Flexible(
              child: Text(
                context.tPlural(AdminTextKeys.companyEmployeeCount, company.employeeCount),
                overflow: TextOverflow.ellipsis,
                style: JitanTextStyles.tableCell.copyWith(color: faded ? JitanColors.disabledText : JitanColors.ink),
              ),
            ),
            AnimatedOpacity(
              opacity: JitanRowHover.maybeOf(context) ?? true ? 1 : 0,
              duration: const Duration(milliseconds: 120),
              child: const Icon(Icons.arrow_forward, size: 14, color: JitanColors.inkMuted),
            ),
          ],
        ),
      ),
    ),
  );
}
