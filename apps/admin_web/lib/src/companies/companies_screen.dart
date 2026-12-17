import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:jitan_api_client/jitan_api_client.dart';
import 'package:jitan_core/jitan_core.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../app/admin_routes.dart';
import '../company_context/current_company.dart';
import '../common/api_failure_text.dart';
import '../employees/add_employee_dialog.dart';
import '../groups/group_state_text.dart';
import '../l10n/admin_text_keys.dart';
import 'add_company_dialog.dart';
import 'companies_controller.dart';
import 'companies_table.dart';
import 'company_dialog.dart';

/// HR/Admin "Companies" (Figma `1666:2`; a company `1672:2`, Add company
/// `1524:233`, just added `1524:350`, nothing yet `1524:453`). IT's database
/// starts empty, so HR adds the companies here; a company holds only its
/// name. Every change is the server's, confirmed before it shows.
class CompaniesScreen extends StatefulWidget {
  const CompaniesScreen({
    super.key,
    required this.api,
    required this.employeesApi,
    required this.assignmentsApi,
    required this.groupsApi,
    required this.schedulesApi,
    this.clock = DateTime.now,
    this.birthdays,
  });

  final CompaniesApi api;

  /// For the first employees of an opened company.
  final EmployeesApi employeesApi;

  /// For taking an employee out of an opened company.
  final EmployeeAssignmentsApi assignmentsApi;

  /// For Add employee, opened from a company.
  final GroupsApi groupsApi;
  final SchedulesApi schedulesApi;
  final DateTime Function() clock;

  /// Whether the server keeps birthdays (GAP-17), asked when Add employee opens.
  final ValueGetter<bool>? birthdays;

  @override
  State<CompaniesScreen> createState() => _CompaniesScreenState();
}

class _CompaniesScreenState extends State<CompaniesScreen> {
  late final CompaniesController _controller = CompaniesController(widget.api)..load();
  Timer? _settle;
  bool _showListControls = false;

  /// How long a company just added stays lit up.
  static const _litFor = Duration(seconds: 3);

  @override
  void dispose() {
    _settle?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _say(String text) => showJitanToast(context, text);

  /// Employees shows the company HR works in: this one, from now on.
  void _openEmployees(CompanySummary company) {
    CurrentCompanyScope.maybeOf(context)?.select(company);
    context.go(AdminRoutes.employees);
  }

  Future<void> _add() async {
    final company = await showAddCompanyDialog(context, api: widget.api, companies: _controller.loaded);
    if (company == null || !mounted) return;
    _controller.put(company, added: true);
    _settle?.cancel();
    _settle = Timer(_litFor, _controller.settle);
    // A company's workplace is a location, added next (Figma `1524:350`).
    showJitanToast(
      context,
      context.t(AdminTextKeys.companyAdded, args: {'name': company.name}),
      actionLabel: context.t(AdminTextKeys.locationAdd),
      onAction: () => context.go(AdminRoutes.addLocation),
    );
  }

  Future<void> _open(CompanySummary company) async {
    final result = await showCompanyDialog(
      context,
      api: widget.api,
      employeesApi: widget.employeesApi,
      assignmentsApi: widget.assignmentsApi,
      company: company,
      companies: _controller.loaded,
      onChanged: _controller.put,
    );
    if (result == null || !mounted) return;
    final (change, saved) = result;
    if (change == CompanyChange.openEmployees) return _openEmployees(saved);
    if (change == CompanyChange.addEmployee) return _addEmployee(saved);
    _controller.put(saved);
    _say(
      context.t(
        switch (change) {
          CompanyChange.renamed => AdminTextKeys.companySaved,
          CompanyChange.deactivated => AdminTextKeys.companyDeactivated,
          _ => AdminTextKeys.companyReactivated,
        },
        args: {'name': saved.name},
      ),
    );
  }

  /// Add employee with [company] already chosen; then the list again, for
  /// the company's new count.
  Future<void> _addEmployee(CompanySummary company) async {
    final added = await showAddEmployeeDialog(
      context,
      employeesApi: widget.employeesApi,
      groupsApi: widget.groupsApi,
      companiesApi: widget.api,
      schedulesApi: widget.schedulesApi,
      initialCompanyId: company.id,
      birthdays: widget.birthdays?.call() ?? false,
    );
    if (added == null || !mounted) return;
    unawaited(_controller.load());
    final (:employee, :setUp) = added;
    final name = [employee.firstName, employee.lastName].whereType<String>().join(' ');
    _say(context.t(setUp ? AdminTextKeys.employeeAddSetUp : AdminTextKeys.employeeAddSuccess, args: {'name': name}));
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _controller,
    builder: (context, _) {
      final state = _controller.state;
      final nothingYet = state is CompaniesLoaded && state.companies.isEmpty && state.search.isEmpty;
      // Wait for the first result, then keep the search field mounted during
      // subsequent requests so typing does not lose focus.
      if (state is CompaniesLoaded) _showListControls = !nothingYet;
      return JitanListPage(
        top: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // With companies to show, the toolbar says it all: the counts are on the filter, Add is beside it.
            JitanPageHeader(
              title: context.t(AdminTextKeys.companyTitle),
              subtitle: _showListControls ? null : context.t(AdminTextKeys.companyListSubtitle),
            ),
            if (_showListControls) ...[
              const SizedBox(height: 24),
              _toolbar(context, state),
              const SizedBox(height: 16),
            ],
          ],
        ),
        list: [_content(context, state)],
      );
    },
  );

  /// One line, all one height (Figma `1669:2`): at the left what is shown,
  /// plain tabs with their counts; at the right what can be done, search
  /// and Add. Narrower, the tabs go above the other two.
  Widget _toolbar(BuildContext context, CompaniesState state) {
    final companies = state is CompaniesLoaded ? state.companies : const <CompanySummary>[];
    final active = companies.where((company) => company.isActive).length;
    final search = JitanSearchField(
      clearTooltip: context.t(CommonTextKeys.searchClear),
      outlined: true,
      leadingIcon: true,
      height: JitanDimensions.controlHeight,
      hintText: context.t(AdminTextKeys.companySearch),
      onChanged: _controller.updateSearch,
    );
    final tabs = JitanTextTabs<CompanyStatusFilter>(
      options: [
        (CompanyStatusFilter.all, context.t(AdminTextKeys.companyFilterAll)),
        (CompanyStatusFilter.active, context.t(CommonTextKeys.statusActive)),
        (CompanyStatusFilter.inactive, context.t(CommonTextKeys.statusInactive)),
      ],
      // While a search is being answered the last counts would be of another list.
      counts: state is! CompaniesLoaded
          ? null
          : {
              CompanyStatusFilter.all: companies.length,
              CompanyStatusFilter.active: active,
              CompanyStatusFilter.inactive: companies.length - active,
            },
      height: JitanDimensions.controlHeight,
      value: _controller.status,
      onChanged: _controller.updateStatus,
    );
    final add = JitanPrimaryButton(
      label: context.t(AdminTextKeys.companyAdd),
      icon: Icons.add,
      height: JitanDimensions.controlHeight,
      onPressed: _add,
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        // A phone: under each other.
        if (constraints.maxWidth < JitanDimensions.phoneBreakpoint) {
          return Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 12, children: [tabs, search, add]);
        }
        // A tablet: the tabs, then search and Add on one line.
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
                  add,
                ],
              ),
            ],
          );
        }
        return Row(
          spacing: 12,
          children: [
            tabs,
            const Spacer(),
            SizedBox(width: 260, child: search),
            add,
          ],
        );
      },
    );
  }

  /// From this width the search, the filter and Add fit on one line.
  static const _oneLineFrom = 860.0;

  Widget _content(BuildContext context, CompaniesState state) => switch (state) {
    // Loading and a failure: one calm line, as on the other lists.
    CompaniesLoading() => _line(GroupStateText(context.t(AdminTextKeys.companyListLoading))),
    // Why it failed ("Can’t reach Jitan"), then Try again.
    CompaniesFailed(:final failure) => _line(
      GroupStateText(
        context.t(AdminTextKeys.companyLoadFailed, args: {'reason': context.t(failureTextKeysFor(failure).title)}),
        onRetry: _controller.load,
      ),
    ),
    // Nothing yet: calm, on the page itself, with the one thing to do.
    CompaniesLoaded(companies: [], search: '') => SliverToBoxAdapter(
      child: JitanEmptyPage(
        title: context.t(AdminTextKeys.companyEmptyTitle),
        message: context.t(AdminTextKeys.companyEmptyMessage),
        actionLabel: context.t(AdminTextKeys.companyAdd),
        onAction: _add,
      ),
    ),
    CompaniesLoaded(companies: [], :final search) => SliverToBoxAdapter(
      child: JitanNoResults(
        title: context.t(AdminTextKeys.companyNoMatchTitle),
        message: context.t(AdminTextKeys.companyNoMatchMessage, args: {'search': search}),
      ),
    ),
    CompaniesLoaded() => switch (_controller.visible) {
      [] => SliverToBoxAdapter(
        child: JitanNoResults(
          title: context.t(AdminTextKeys.companyNoMatchTitle),
          message: context.t(AdminTextKeys.companyNoneWithStatus),
        ),
      ),
      final companies => CompaniesTable(
        companies: companies,
        now: widget.clock(),
        fresh: _controller.fresh,
        onOpen: _open,
        onEmployees: _openEmployees,
      ),
    },
  };

  static Widget _line(Widget child) => SliverToBoxAdapter(
    child: Padding(padding: const EdgeInsets.only(top: 4), child: child),
  );
}
