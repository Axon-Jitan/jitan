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
import '../groups/group_state_text.dart';
import '../l10n/admin_text_keys.dart';
import 'add_company_dialog.dart';
import 'companies_controller.dart';
import 'companies_table.dart';
import 'company_dialog.dart';

/// HR/Admin "Companies" (Figma `1666:2`; a company `1666:179`, Add company
/// `1524:233`, just added `1524:350`, nothing yet `1524:453`). IT's database
/// starts empty, so HR adds the companies here; a company holds only its
/// name. Every change is the server's, confirmed before it shows.
class CompaniesScreen extends StatefulWidget {
  const CompaniesScreen({super.key, required this.api, required this.employeesApi, this.clock = DateTime.now});

  final CompaniesApi api;

  /// For the first employees of an opened company.
  final EmployeesApi employeesApi;
  final DateTime Function() clock;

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
      company: company,
      companies: _controller.loaded,
    );
    if (result == null || !mounted) return;
    final (change, saved) = result;
    if (change == CompanyChange.openEmployees) return _openEmployees(saved);
    _controller.put(saved);
    _say(
      context.t(switch (change) {
        CompanyChange.renamed => AdminTextKeys.companySaved,
        CompanyChange.deactivated => AdminTextKeys.companyDeactivated,
        _ => AdminTextKeys.companyReactivated,
      }, args: {'name': saved.name}),
    );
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
            JitanPageHeader(
              title: context.t(AdminTextKeys.companyTitle),
              subtitle: switch (state) {
                CompaniesLoaded(:final companies, search: '') when companies.isNotEmpty => _count(context, companies),
                _ => context.t(AdminTextKeys.companyListSubtitle),
              },
              action: nothingYet || state is! CompaniesLoaded
                  ? null
                  : JitanPrimaryButton(
                      label: context.t(AdminTextKeys.companyAdd),
                      icon: Icons.add,
                      height: JitanDimensions.controlHeight,
                      onPressed: _add,
                    ),
            ),
            if (_showListControls) ...[
              const SizedBox(height: 36),
              _toolbar(context),
              const SizedBox(height: 20),
            ],
          ],
        ),
        list: [_content(context, state)],
      );
    },
  );

  /// "6 active · 1 inactive"; just "7 companies" while none is switched off.
  static String _count(BuildContext context, List<CompanySummary> companies) {
    final inactive = companies.where((company) => !company.isActive).length;
    return inactive == 0
        ? context.tPlural(AdminTextKeys.companyCount, companies.length)
        : context.t(
            AdminTextKeys.companyCountByStatus,
            args: {'active': companies.length - inactive, 'inactive': inactive},
          );
  }

  Widget _toolbar(BuildContext context) {
    final search = JitanSearchField(
      clearTooltip: context.t(CommonTextKeys.searchClear),
      outlined: true,
      hintText: context.t(AdminTextKeys.companySearch),
      onChanged: _controller.updateSearch,
    );
    final pills = JitanPillSwitch<CompanyStatusFilter>(
      options: [
        (CompanyStatusFilter.all, context.t(AdminTextKeys.companyFilterAll)),
        (CompanyStatusFilter.active, context.t(CommonTextKeys.statusActive)),
        (CompanyStatusFilter.inactive, context.t(CommonTextKeys.statusInactive)),
      ],
      value: _controller.status,
      onChanged: _controller.updateStatus,
    );
    return LayoutBuilder(
      builder: (context, constraints) => constraints.maxWidth < JitanDimensions.phoneBreakpoint
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 12,
              children: [search, pills],
            )
          : Row(
              spacing: 12,
              children: [SizedBox(width: 320, child: search), pills],
            ),
    );
  }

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

  static Widget _line(Widget child) => SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.only(top: 4), child: child));
}

