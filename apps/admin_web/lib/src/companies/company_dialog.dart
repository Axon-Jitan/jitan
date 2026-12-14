import 'dart:async';

import 'package:flutter/material.dart';
import 'package:jitan_api_client/jitan_api_client.dart';
import 'package:jitan_core/jitan_core.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../l10n/admin_text_keys.dart';
import 'company_text.dart';
import 'remove_from_company_dialog.dart';

/// What a company pop-up did, once the server confirmed. [addEmployee] and
/// [openEmployees] only say where HR goes next.
enum CompanyChange { renamed, deactivated, reactivated, openEmployees, addEmployee }

/// Opens a company (Figma `1672:2`); what changed and the company as the
/// server answered, or `null` when closed without a change. [onChanged]
/// hears of the company while the panel stays open (an employee taken out).
Future<(CompanyChange, CompanySummary)?> showCompanyDialog(
  BuildContext context, {
  required CompaniesApi api,
  required EmployeesApi employeesApi,
  required EmployeeAssignmentsApi assignmentsApi,
  required CompanySummary company,
  required List<CompanySummary> companies,
  ValueChanged<CompanySummary>? onChanged,
}) => showJitanSidePanel<(CompanyChange, CompanySummary)>(
  context,
  builder: (_) => CompanyDialog(
    api: api,
    employeesApi: employeesApi,
    assignmentsApi: assignmentsApi,
    company: company,
    companies: companies,
    onChanged: onChanged,
  ),
);

/// A company in a side panel: its name to edit (Save stays off until it
/// changes); its first employees on thin lines, each with "Take out" under
/// the pointer, "Add employee" beside the heading and one way to all of
/// them; Deactivate (or Reactivate) in its own quiet block that says what it
/// does, saved at once; and when it last changed beside the buttons.
class CompanyDialog extends StatefulWidget {
  const CompanyDialog({
    super.key,
    required this.api,
    required this.employeesApi,
    required this.assignmentsApi,
    required this.company,
    required this.companies,
    this.onChanged,
  });

  /// How many employees the panel shows.
  static const employeesShown = 5;

  final CompaniesApi api;
  final EmployeesApi employeesApi;
  final EmployeeAssignmentsApi assignmentsApi;
  final CompanySummary company;

  /// Every loaded company, for the name check while typing.
  final List<CompanySummary> companies;
  final ValueChanged<CompanySummary>? onChanged;

  @override
  State<CompanyDialog> createState() => _CompanyDialogState();
}

class _CompanyDialogState extends State<CompanyDialog> {
  late final _name = TextEditingController(text: widget.company.name);

  /// The company as the server last answered: its employees can change here.
  late CompanySummary _company = widget.company;

  /// The employee under the pointer, who shows "Take out".
  int? _hovered;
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
    if (_company.employeeCount > 0) _loadEmployees();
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

  void _viewEmployees() => Navigator.of(context).pop((CompanyChange.openEmployees, _company));

  void _addEmployee() => Navigator.of(context).pop((CompanyChange.addEmployee, _company));

  /// Asks, takes the employee out, then shows the company as the server has
  /// it now: its employees and how many.
  Future<void> _takeOut(EmployeeSummary employee) async {
    final removed = await showRemoveFromCompanyDialog(
      context,
      api: widget.assignmentsApi,
      company: _company,
      employee: employee,
    );
    if (!removed || !mounted) return;
    setState(() => _employees = [...?_employees?.where((e) => e.id != employee.id)]);
    unawaited(_loadEmployees());
    try {
      final fresh = (await widget.api.listCompanies()).where((c) => c.id == _company.id).firstOrNull;
      if (fresh == null || !mounted) return;
      setState(() => _company = fresh);
      widget.onChanged?.call(fresh);
    } on ApiClientException {
      // The count stays as it was until the list is loaded again.
    }
  }

  static final _quiet = JitanTextStyles.tableCell.copyWith(fontSize: 13, color: JitanColors.inkMuted);
  static final _link = JitanTextStyles.tableCellStrong.copyWith(fontSize: 13);

  static ButtonStyle _linkStyle(Color colour) => TextButton.styleFrom(
    foregroundColor: colour,
    padding: const EdgeInsets.symmetric(horizontal: 4),
    minimumSize: const Size(0, 28),
    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
  );

  /// "Employees 22" and, at the right, Add employee (a company that can be
  /// chosen only).
  Widget _employeesHeading(BuildContext context) => SizedBox(
    height: 28,
    child: Row(
      children: [
        Text(context.t(AdminTextKeys.companyEmployees), style: _quiet.copyWith(fontWeight: FontWeight.w500)),
        if (_company.employeeCount > 0) ...[const SizedBox(width: 6), Text('${_company.employeeCount}', style: _quiet)],
        const Spacer(),
        if (_company.isActive)
          Transform.translate(
            offset: const Offset(4, 0),
            child: TextButton.icon(
              onPressed: _busy ? null : _addEmployee,
              style: _linkStyle(JitanColors.ink),
              icon: const Icon(Icons.add, size: 14),
              label: Text(context.t(AdminTextKeys.employeeAddAction), style: _link),
            ),
          ),
      ],
    ),
  );

  /// The first employees on thin lines and the way to all of them, or one
  /// quiet line: none yet, loading, or why they are not shown (with Try again).
  Widget _employeesList(BuildContext context) {
    if (_company.employeeCount == 0) return Text(context.t(AdminTextKeys.companyNoEmployees), style: _quiet);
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final employee in employees.take(CompanyDialog.employeesShown)) _employee(context, employee),
        const SizedBox(height: 8),
        Transform.translate(
          offset: const Offset(-4, 0),
          child: TextButton(
            onPressed: _busy ? null : _viewEmployees,
            style: _linkStyle(JitanColors.ink),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 4,
              children: [
                Text(context.tPlural(AdminTextKeys.companyViewAll, _company.employeeCount), style: _link),
                const Icon(Icons.arrow_forward, size: 14),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// One employee: under the pointer the code gives way to "Take out", so
  /// nothing in the row moves; without a pointer (a phone) it stands after
  /// the code.
  Widget _employee(BuildContext context, EmployeeSummary employee) {
    final names = [employee.firstName, employee.lastName].whereType<String>().where((part) => part.isNotEmpty);
    final touch = MediaQuery.sizeOf(context).width < JitanDimensions.phoneBreakpoint;
    final takeOut = TextButton(
      onPressed: _busy ? null : () => _takeOut(employee),
      style: _linkStyle(JitanColors.errorStrong),
      child: Text(
        context.t(AdminTextKeys.removeAssignmentConfirm),
        style: _link.copyWith(color: JitanColors.errorStrong),
      ),
    );
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = employee.id),
      onExit: (_) => setState(() => _hovered = _hovered == employee.id ? null : _hovered),
      child: Container(
        height: 48,
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: JitanColors.inputBorder)),
        ),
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
            const SizedBox(width: 12),
            if (touch) ...[
              if (names.isNotEmpty) Text(employee.code, style: _quiet),
              const SizedBox(width: 8),
              takeOut,
            ] else if (_hovered == employee.id)
              Transform.translate(offset: const Offset(4, 0), child: takeOut)
            else if (names.isNotEmpty)
              Text(employee.code, style: _quiet),
          ],
        ),
      ),
    );
  }

  /// Deactivate in its own quiet block under the employees: what it is,
  /// what it does, and the one small button. An inactive company says so
  /// first instead, in a calm band with Reactivate (Figma `1680:2`).
  Widget _activeBlock(BuildContext context) {
    final active = _company.isActive;
    final colour = active ? JitanColors.errorStrong : JitanColors.ink;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: active ? null : JitanColors.tableHeader,
        border: active ? Border.all(color: JitanColors.inputBorder) : null,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 2,
              children: [
                Text(
                  context.t(active ? AdminTextKeys.companyDeactivateTitle : AdminTextKeys.companyInactiveTitle),
                  style: JitanTextStyles.tableCellStrong,
                ),
                // What it does, so nobody fears losing the company.
                Text(
                  context.t(active ? AdminTextKeys.companyDeactivateNote : AdminTextKeys.companyInactiveNote),
                  style: _quiet.copyWith(fontSize: 12),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          OutlinedButton(
            onPressed: _busy
                ? null
                : () => active
                      ? _run(CompanyChange.deactivated, () => widget.api.deactivate(_company.id))
                      : _run(CompanyChange.reactivated, () => widget.api.reactivate(_company.id)),
            style: OutlinedButton.styleFrom(
              foregroundColor: colour,
              backgroundColor: JitanColors.surface,
              side: const BorderSide(color: JitanColors.inputBorder),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              minimumSize: const Size(0, 36),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text(
              context.t(active ? AdminTextKeys.companyDeactivate : AdminTextKeys.companyReactivate),
              style: _link.copyWith(color: colour),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final company = _company;
    final taken = _taken?.name ?? _serverTaken;
    final updated = company.lastUpdatedAt;
    final status = context.t(company.isActive ? CommonTextKeys.statusActive : CommonTextKeys.statusInactive);
    final none = company.employeeCount == 0;
    final employees = context.tPlural(AdminTextKeys.companyEmployeeCount, company.employeeCount);
    return JitanSidePanel(
      onClose: _busy ? null : () => Navigator.of(context).pop(),
      leading: JitanInitials(JitanInitials.lettersOf(company.name), size: 44, faded: !company.isActive),
      title: company.name,
      // Without employees only the status: "No employees yet" is said once, below.
      subtitle: none ? status : '$status · $employees',
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Inactive: that first, with the way back.
          if (!company.isActive) ...[_activeBlock(context), const SizedBox(height: 24)],
          JitanTextField(
            label: context.t(AdminTextKeys.companyName),
            controller: _name,
            maxLength: CompanyRequest.maxNameLength,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _save(),
            errorText: taken == null ? null : context.t(AdminTextKeys.companyNameTaken, args: {'name': taken}),
          ),
          // An inactive company without employees has none to show and none to add.
          if (company.isActive || !none) ...[
            const SizedBox(height: 24),
            _employeesHeading(context),
            const SizedBox(height: 4),
            _employeesList(context),
          ],
          if (company.isActive) ...[const SizedBox(height: 32), _activeBlock(context)],
          if (_failed) ...[
            const SizedBox(height: 12),
            Text(context.t(AdminTextKeys.companySaveFailed), style: JitanTextStyles.fieldError),
          ],
        ],
      ),
      // A thin line above the bottom row.
      footer: const Divider(height: 1, thickness: 1, color: JitanColors.inputBorder),
      leadingActions: [
        if (updated != null)
          Text(
            context.t(AdminTextKeys.companyLastChanged, args: {'when': CompanyText.updatedExactly(context, updated)}),
            style: _quiet,
          ),
      ],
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
