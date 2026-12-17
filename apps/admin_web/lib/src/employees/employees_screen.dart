import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:jitan_api_client/jitan_api_client.dart';
import 'package:jitan_core/jitan_core.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../app/admin_routes.dart';
import '../common/api_failure_text.dart';
import '../company_context/company_switcher.dart';
import '../company_context/current_company.dart';
import '../l10n/admin_text_keys.dart';
import 'add_employee_dialog.dart';
import 'link_employee_company_dialog.dart';
import 'assignments/manage_assignments_dialog.dart';
import 'employee_dialog.dart';
import 'employee_standing.dart';
import 'employees_controller.dart';
import 'employees_table.dart';
import 'deactivate_employee_dialog.dart';
import 'reset_access_dialog.dart';
import 'temporary_qr/temporary_qr_dialog.dart';

/// HR/Admin "Employees" page (Figma `1531:2`): the employees of the company
/// chosen on the right ("All companies" or one), with search and the status
/// buttons. A row opens the employee (`1531:259`, not set up `1531:459`).
/// "Import" opens Import employees.
class EmployeesScreen extends StatefulWidget {
  const EmployeesScreen({
    super.key,
    required this.api,
    required this.groupsApi,
    required this.companiesApi,
    required this.schedulesApi,
    required this.assignmentsApi,
    this.status,
    this.search,
    this.birthdays,
  });

  final EmployeesApi api;
  final GroupsApi groupsApi;
  final CompaniesApi companiesApi;
  final SchedulesApi schedulesApi;
  final EmployeeAssignmentsApi assignmentsApi;

  /// Whether the server keeps birthdays (GAP-17), asked when Add employee opens.
  final ValueGetter<bool>? birthdays;

  /// Opened from the Dashboard: the status filter at first.
  final EmployeeStatusFilter? status;

  /// Opened from the Dashboard for one employee: the search at first.
  final String? search;

  @override
  State<EmployeesScreen> createState() => _EmployeesScreenState();
}

class _EmployeesScreenState extends State<EmployeesScreen> {
  EmployeesController? _controller;
  CompanySummary? _company;
  var _started = false;

  /// The search text, owned here so it survives any rebuild of the toolbar.
  late final _searchText = TextEditingController(text: widget.search ?? '');

  late String _search = widget.search ?? '';
  late EmployeeStatusFilter _status = widget.status ?? EmployeeStatusFilter.all;

  /// Every company, to name an employee's in their pop-up.
  List<CompanySummary> _companies = const [];

  @override
  void initState() {
    super.initState();
    _loadCompanies();
  }

  Future<void> _loadCompanies() async {
    try {
      final companies = await widget.companiesApi.listCompanies();
      if (mounted) _companies = companies;
    } on ApiClientException {
      // Only the names in a pop-up depend on it; they show "—" without.
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final company = CurrentCompanyScope.of(context).company;
    if (_started && company?.id == _company?.id) return;
    // Another filter: a fresh list, with the search HR typed. No company
    // chosen lists every company's employees.
    _started = true;
    _company = company;
    _controller?.dispose();
    _controller = EmployeesController(widget.api, companyId: company?.id, search: _search)..load();
  }

  @override
  void dispose() {
    _controller?.dispose();
    _searchText.dispose();
    super.dispose();
  }

  void _say(String text, {bool failed = false}) => showJitanToast(context, text, failed: failed);

  Future<void> _addEmployee() async {
    final added = await showAddEmployeeDialog(
      context,
      employeesApi: widget.api,
      groupsApi: widget.groupsApi,
      companiesApi: widget.companiesApi,
      schedulesApi: widget.schedulesApi,
      birthdays: widget.birthdays?.call() ?? false,
    );
    if (added == null || !mounted) return;
    final current = CurrentCompanyScope.of(context);
    if (added.employee.companyIds.isEmpty && current.company != null) {
      current.select(null); // didChangeDependencies loads the new scope.
    } else {
      await _controller?.load();
    }
    if (!mounted) return;
    final (:employee, :setUp) = added;
    final name = [employee.firstName, employee.lastName].whereType<String>().join(' ');
    _say(context.t(setUp ? AdminTextKeys.employeeAddSetUp : AdminTextKeys.employeeAddSuccess, args: {'name': name}));
  }

  /// A row: the employee's pop-up, then what HR chose there.
  ///
  /// The actions are company-scoped endpoints: the filter company, or with
  /// every company listed, one the employee belongs to (the same person and
  /// the same result in each).
  Future<void> _open(CompanySummary? company, EmployeeSummary employee) async {
    final companyId = company?.id ?? employee.companyIds.firstOrNull;
    if (companyId == null) {
      final linked = await showJitanModal<bool>(
        context,
        barrierDismissible: false,
        builder: (_) => LinkEmployeeCompanyDialog(api: widget.api, companiesApi: widget.companiesApi, employee: employee),
      );
      if (linked == true && mounted) await _controller?.load();
      return;
    }
    final result = await showEmployeeDialog(context, api: widget.api, employee: employee, companyId: companyId, companies: _companies);
    if (result == null || !mounted) return;
    final (choice, details) = result;
    final name = [details.firstName, details.lastName].whereType<String>().join(' ');
    final who = name.isEmpty ? details.code : name;
    switch (choice) {
      case EmployeeChoice.assignments:
        final saved = context.t(AdminTextKeys.assignmentsSaved);
        if (!await showManageAssignmentsDialog(context, api: widget.assignmentsApi, employee: details, schedulesApi: widget.schedulesApi)) {
          return;
        }
        _say(saved);
      case EmployeeChoice.setUpQr:
        // After Reset account access the recovery QR applies; onboarding is
        // only for an employee who never had a password (server rule).
        final recovery = details.accessResetPending;
        final done = context.t(recovery ? AdminTextKeys.employeeNewPasswordDone : AdminTextKeys.employeeSetUpDone, args: {'name': who});
        final used = await showTemporaryQrDialog(
          context,
          employeesApi: widget.api,
          employee: qrEmployeeOf(details),
          purpose: recovery ? TemporaryQrPurpose.recovery : TemporaryQrPurpose.onboarding,
        );
        if (used) _say(done);
      case EmployeeChoice.resetAccess:
        final success = context.t(AdminTextKeys.employeeResetAccessSuccess, args: {'name': who});
        if (!await showResetAccessDialog(context, employeesApi: widget.api, employee: details)) return;
        _say(success);
        if (!mounted) return;
        // Figma 207:6: after the reset, HR/Admin shows the recovery QR.
        final done = context.t(AdminTextKeys.employeeNewPasswordDone, args: {'name': who});
        final used = await showTemporaryQrDialog(
          context,
          employeesApi: widget.api,
          employee: qrEmployeeOf(details),
          purpose: TemporaryQrPurpose.recovery,
        );
        if (used) _say(done);
      case EmployeeChoice.deactivate:
        final success = context.t(AdminTextKeys.employeeDeactivated, args: {'name': who});
        if (!await showDeactivateEmployeeDialog(context, employeesApi: widget.api, employee: employee, companyId: companyId)) {
          return;
        }
        _say(success);
      case EmployeeChoice.reactivate:
        // Undoing needs no question (like a company, Figma 1534:188).
        final success = context.t(AdminTextKeys.employeeReactivated, args: {'name': who});
        try {
          await widget.api.reactivate(companyId, employee.id);
        } on ApiClientException catch (failure) {
          if (mounted) _say(context.t(failureTextKeysFor(failure).message), failed: true);
          return;
        }
        _say(success);
    }
    await _controller?.load();
  }

  @override
  Widget build(BuildContext context) {
    final company = _company;
    final controller = _controller;
    // Rebuilt with the list, so the counts on the tabs follow it.
    Widget top() => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // The title alone, and at its right whose employees these are.
        JitanPageHeader(
          title: context.t(AdminTextKeys.employeeTitle),
          action: CompanySwitcher(companiesApi: widget.companiesApi),
        ),
        const SizedBox(height: 24),
        _toolbar(context),
        const SizedBox(height: 16),
      ],
    );
    return JitanListPage(
      top: controller == null ? top() : ListenableBuilder(listenable: controller, builder: (context, _) => top()),
      list: [
        if (controller != null) ListenableBuilder(listenable: controller, builder: (context, _) => _content(context, company, controller)),
      ],
    );
  }

  /// From this width the tabs, the search and the two buttons fit on one line.
  static const _oneLineFrom = 940.0;

  /// One line, all one height (Figma `1682:2`): at the left what is shown,
  /// plain tabs with their counts; at the right what can be done: search,
  /// Import and Add employee. Narrower, the tabs go above the rest.
  Widget _toolbar(BuildContext context) {
    final search = JitanSearchField(
      controller: _searchText,
      clearTooltip: context.t(CommonTextKeys.searchClear),
      outlined: true,
      leadingIcon: true,
      height: JitanDimensions.controlHeight,
      hintText: context.t(AdminTextKeys.employeeSearch),
      onChanged: (text) {
        _search = text;
        _controller?.updateSearch(text);
      },
    );
    final state = _controller?.state;
    final tabs = JitanTextTabs<EmployeeStatusFilter>(
      options: [
        (EmployeeStatusFilter.all, context.t(AdminTextKeys.employeeFilterAll)),
        (EmployeeStatusFilter.active, context.t(CommonTextKeys.statusActive)),
        (EmployeeStatusFilter.notSetUp, context.t(AdminTextKeys.employeeNotSetUp)),
        (EmployeeStatusFilter.inactive, context.t(CommonTextKeys.statusInactive)),
      ],
      // While a list is being loaded the last counts would be of another one.
      counts: state is! EmployeesLoaded
          ? null
          : {for (final filter in EmployeeStatusFilter.values) filter: state.employees.where(filter.lets).length},
      height: JitanDimensions.controlHeight,
      value: _status,
      onChanged: (value) => setState(() => _status = value),
    );
    final import = JitanOutlineButton(
      label: context.t(AdminTextKeys.employeeImportAction),
      height: JitanDimensions.controlHeight,
      // The company is chosen on the Import page; the filter is only a filter.
      onPressed: () => context.go(AdminRoutes.employeeImport),
    );
    final add = JitanPrimaryButton(
      label: context.t(AdminTextKeys.employeeAddAction),
      icon: Icons.add,
      height: JitanDimensions.controlHeight,
      // The company is chosen in the wizard; the filter is only a filter.
      onPressed: _addEmployee,
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        // A phone: under each other, the two buttons side by side.
        if (constraints.maxWidth < JitanDimensions.phoneBreakpoint) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 12,
            children: [
              tabs,
              search,
              Wrap(spacing: 12, runSpacing: 10, children: [import, add]),
            ],
          );
        }
        // A tablet: the tabs, then search and the buttons on one line.
        if (constraints.maxWidth < _oneLineFrom) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 12,
            children: [
              tabs,
              Row(
                spacing: 12,
                children: [
                  Expanded(child: search),
                  import,
                  add,
                ],
              ),
            ],
          );
        }
        return Row(
          spacing: 12,
          children: [
            // The tabs take what is left and scroll sideways before anything overflows.
            Expanded(child: Align(alignment: Alignment.centerLeft, child: tabs)),
            SizedBox(width: 260, child: search),
            import,
            add,
          ],
        );
      },
    );
  }

  Widget _content(BuildContext context, CompanySummary? company, EmployeesController controller) => switch (controller.state) {
    EmployeesLoading() => _centered(JitanLoadingState(label: context.t(AdminTextKeys.employeeListLoading))),
    EmployeesFailed(:final failure) => _centered(_error(context, failure, controller)),
    EmployeesLoaded(employees: [], search: '') => _centered(
      JitanEmptyState(
        title: context.t(AdminTextKeys.employeeEmptyTitle),
        message: company == null
            ? context.t(AdminTextKeys.employeeEmptyMessageAll)
            : context.t(AdminTextKeys.employeeEmptyMessage, args: {'company': company.name}),
      ),
    ),
    EmployeesLoaded(:final employees) => switch ([
      for (final e in employees)
        if (_status.lets(e)) e,
    ]) {
      [] => _centered(
        JitanEmptyState(title: context.t(AdminTextKeys.employeeNoMatchTitle), message: context.t(AdminTextKeys.employeeNoMatch)),
      ),
      final visible => EmployeesTable(employees: visible, onOpen: (employee) => _open(company, employee)),
    },
  };

  Widget _error(BuildContext context, ApiClientException failure, EmployeesController controller) {
    final keys = failureTextKeysFor(failure);
    return JitanErrorState(
      title: context.t(keys.title),
      message: context.t(keys.message),
      retryLabel: context.t(CommonTextKeys.retry),
      onRetry: controller.load,
    );
  }

  static Widget _centered(Widget child) => JitanTableStateSliver(child: child);
}
