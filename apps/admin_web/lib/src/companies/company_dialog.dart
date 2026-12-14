import 'package:flutter/material.dart';
import 'package:jitan_api_client/jitan_api_client.dart';
import 'package:jitan_core/jitan_core.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../l10n/admin_text_keys.dart';
import 'company_text.dart';

/// What a company pop-up did, once the server confirmed.
enum CompanyChange { renamed, deactivated, reactivated, openEmployees }

/// Opens a company (Figma `1666:179`); what changed and the company as the
/// server answered, or `null` when closed without a change.
Future<(CompanyChange, CompanySummary)?> showCompanyDialog(
  BuildContext context, {
  required CompaniesApi api,
  required EmployeesApi employeesApi,
  required CompanySummary company,
  required List<CompanySummary> companies,
}) => showJitanSidePanel<(CompanyChange, CompanySummary)>(
  context,
  builder: (_) => CompanyDialog(api: api, employeesApi: employeesApi, company: company, companies: companies),
);

/// A company in a side panel: its name to edit (Save stays off until it
/// changes), its first employees with a way to all of them, when it last
/// changed, and a quiet Deactivate (or Reactivate) on the left that says
/// what it does, saved at once.
class CompanyDialog extends StatefulWidget {
  const CompanyDialog({
    super.key,
    required this.api,
    required this.employeesApi,
    required this.company,
    required this.companies,
  });

  /// How many employees the panel shows before "and 17 more".
  static const employeesShown = 5;

  final CompaniesApi api;
  final EmployeesApi employeesApi;
  final CompanySummary company;

  /// Every loaded company, for the name check while typing.
  final List<CompanySummary> companies;

  @override
  State<CompanyDialog> createState() => _CompanyDialogState();
}

class _CompanyDialogState extends State<CompanyDialog> {
  late final _name = TextEditingController(text: widget.company.name);
  bool _busy = false;
  bool _failed = false;
  String? _serverTaken;

  /// The company's employees; `null` while loading or after a failure.
  List<EmployeeSummary>? _employees;
  bool _employeesFailed = false;

  @override
  void initState() {
    super.initState();
    _name.addListener(() => setState(() => _serverTaken = null));
    if (widget.company.employeeCount > 0) _loadEmployees();
  }

  Future<void> _loadEmployees() async {
    setState(() => _employeesFailed = false);
    try {
      final employees = await widget.employeesApi.listForCompany(widget.company.id);
      if (mounted) setState(() => _employees = employees);
    } on ApiClientException {
      if (mounted) setState(() => _employeesFailed = true);
    }
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  CompanySummary? get _taken {
    final typed = CompanyText.comparable(_name.text);
    return widget.companies
        .where((c) => c.id != widget.company.id && typed.isNotEmpty && CompanyText.comparable(c.name) == typed)
        .firstOrNull;
  }

  bool get _changed => _name.text.trim() != widget.company.name;
  bool get _ready => _changed && _name.text.trim().isNotEmpty && _taken == null && !_busy;

  Future<void> _run(CompanyChange change, Future<CompanySummary> Function() call) async {
    setState(() {
      _busy = true;
      _failed = false;
    });
    try {
      final company = await call();
      if (mounted) Navigator.of(context).pop((change, company));
    } on ApiClientException catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        if (e.error?.code == ApiErrorCode.duplicateCompanyName) {
          _serverTaken = _name.text.trim();
        } else {
          _failed = true;
        }
      });
    }
  }

  void _save() {
    if (!_ready) return;
    _run(CompanyChange.renamed, () => widget.api.rename(widget.company.id, CompanyRequest(name: _name.text.trim())));
  }

  void _viewEmployees() => Navigator.of(context).pop((CompanyChange.openEmployees, widget.company));

  static final _quiet = JitanTextStyles.tableCell.copyWith(fontSize: 13, color: JitanColors.inkMuted);

  /// "Employees" and, at the right, the way to all of them.
  Widget _employeesHeading(BuildContext context) => Row(
    children: [
      Expanded(
        child: Text(context.t(AdminTextKeys.companyEmployees), style: _quiet.copyWith(fontWeight: FontWeight.w500)),
      ),
      if (widget.company.employeeCount > 0)
        TextButton(
          onPressed: _busy ? null : _viewEmployees,
          style: TextButton.styleFrom(
            foregroundColor: JitanColors.ink,
            padding: const EdgeInsets.symmetric(horizontal: 4),
            minimumSize: const Size(0, 28),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 4,
            children: [
              Text(
                context.t(AdminTextKeys.companyViewAll, args: {'count': widget.company.employeeCount}),
                style: JitanTextStyles.tableCellStrong.copyWith(fontSize: 13),
              ),
              const Icon(Icons.arrow_forward, size: 14),
            ],
          ),
        ),
    ],
  );

  /// The first employees in a card, or one quiet line: none yet, loading,
  /// or why they are not shown (with Try again).
  Widget _employeesList(BuildContext context) {
    if (widget.company.employeeCount == 0) return Text(context.t(AdminTextKeys.companyNoEmployees), style: _quiet);
    if (_employeesFailed) {
      return Align(
        alignment: Alignment.centerLeft,
        child: InkWell(
          borderRadius: BorderRadius.circular(6),
          onTap: _loadEmployees,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Text(context.t(AdminTextKeys.companyEmployeesFailed), style: _quiet),
          ),
        ),
      );
    }
    final employees = _employees;
    if (employees == null) return Text(context.t(AdminTextKeys.companyEmployeesLoading), style: _quiet);
    final shown = employees.take(CompanyDialog.employeesShown).toList();
    final more = widget.company.employeeCount - shown.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (shown.isNotEmpty)
          DecoratedBox(
            decoration: BoxDecoration(
              border: Border.all(color: JitanColors.inputBorder),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              children: [
                for (final (i, employee) in shown.indexed)
                  DecoratedBox(
                    decoration: BoxDecoration(
                      border: i == 0 ? null : const Border(top: BorderSide(color: JitanColors.inputBorder)),
                    ),
                    child: _employee(employee),
                  ),
              ],
            ),
          ),
        if (more > 0) ...[
          const SizedBox(height: 10),
          Text(context.t(AdminTextKeys.companyMoreEmployees, args: {'count': more}), style: _quiet),
        ],
      ],
    );
  }

  Widget _employee(EmployeeSummary employee) {
    final names = [employee.firstName, employee.lastName].whereType<String>().where((part) => part.isNotEmpty);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          JitanInitials.person(names, fallback: employee.code, size: 30),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              names.isEmpty ? employee.code : names.join(' '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: JitanTextStyles.tableCell.copyWith(fontWeight: FontWeight.w500),
            ),
          ),
          if (names.isNotEmpty) ...[const SizedBox(width: 12), Text(employee.code, style: _quiet)],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final company = widget.company;
    final taken = _taken?.name ?? _serverTaken;
    final updated = company.lastUpdatedAt;
    final status = context.t(company.isActive ? CommonTextKeys.statusActive : CommonTextKeys.statusInactive);
    final employees = company.employeeCount == 0
        ? context.t(AdminTextKeys.companyNoEmployees)
        : context.tPlural(AdminTextKeys.companyEmployeeCount, company.employeeCount);
    return JitanSidePanel(
      onClose: _busy ? null : () => Navigator.of(context).pop(),
      leading: JitanInitials(JitanInitials.lettersOf(company.name), size: 44, faded: !company.isActive),
      title: company.name,
      subtitle: '$status · $employees',
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          JitanTextField(
            label: context.t(AdminTextKeys.companyName),
            controller: _name,
            maxLength: CompanyRequest.maxNameLength,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _save(),
            errorText: taken == null ? null : context.t(AdminTextKeys.companyNameTaken, args: {'name': taken}),
          ),
          const SizedBox(height: 28),
          _employeesHeading(context),
          const SizedBox(height: 8),
          _employeesList(context),
          if (updated != null) ...[
            const SizedBox(height: 28),
            Text(
              context.t(AdminTextKeys.companyLastChanged, args: {'when': CompanyText.updatedExactly(context, updated)}),
              style: _quiet,
            ),
          ],
          if (_failed) ...[
            const SizedBox(height: 12),
            Text(context.t(AdminTextKeys.companySaveFailed), style: JitanTextStyles.fieldError),
          ],
        ],
      ),
      leadingActions: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            TextButton(
              onPressed: _busy
                  ? null
                  : () => company.isActive
                        ? _run(CompanyChange.deactivated, () => widget.api.deactivate(company.id))
                        : _run(CompanyChange.reactivated, () => widget.api.reactivate(company.id)),
              style: TextButton.styleFrom(
                foregroundColor: company.isActive ? JitanColors.errorStrong : JitanColors.ink,
                padding: EdgeInsets.zero,
                minimumSize: const Size(0, 28),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Text(
                context.t(company.isActive ? AdminTextKeys.companyDeactivate : AdminTextKeys.companyReactivate),
                style: JitanTextStyles.tableCellStrong.copyWith(
                  color: company.isActive ? JitanColors.errorStrong : JitanColors.ink,
                ),
              ),
            ),
            // What it does, so nobody fears losing the company.
            Text(
              context.t(company.isActive ? AdminTextKeys.companyDeactivateNote : AdminTextKeys.companyReactivateNote),
              style: _quiet.copyWith(fontSize: 12),
            ),
          ],
        ),
      ],
      // Close and Save together on the right, Deactivate alone on the left.
      actions: [
        Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 12,
          children: [
            JitanSecondaryButton(
              label: context.t(AdminTextKeys.companyClose),
              onPressed: () => Navigator.of(context).pop(),
            ),
            JitanPrimaryButton(
              label: context.t(AdminTextKeys.companySave),
              busy: _busy,
              onPressed: _ready ? _save : null,
            ),
          ],
        ),
      ],
    );
  }
}
