import 'package:flutter/material.dart';
import 'package:jitan_api_client/jitan_api_client.dart';
import 'package:jitan_core/jitan_core.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../common/api_failure_text.dart';
import '../companies/add_company_dialog.dart';
import '../l10n/admin_text_keys.dart';

/// The first company of an employee saved before any assignment was chosen.
class LinkEmployeeCompanyDialog extends StatefulWidget {
  const LinkEmployeeCompanyDialog({super.key, required this.api, required this.companiesApi, required this.employee});
  final EmployeesApi api;
  final CompaniesApi companiesApi;
  final EmployeeSummary employee;

  @override
  State<LinkEmployeeCompanyDialog> createState() => _LinkEmployeeCompanyDialogState();
}

class _LinkEmployeeCompanyDialogState extends State<LinkEmployeeCompanyDialog> {
  List<CompanySummary>? _companies;
  int? _selected;
  bool _busy = false;
  bool _missing = false;
  ApiClientException? _failure;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _failure = null);
    try {
      final companies = await widget.companiesApi.listCompanies();
      if (mounted) setState(() => _companies = companies.where((c) => c.isActive).toList());
    } on ApiClientException catch (e) {
      if (mounted) setState(() => _failure = e);
    }
  }

  Future<void> _create() async {
    final company = await showAddCompanyDialog(context, api: widget.companiesApi, companies: _companies ?? []);
    if (!mounted || company == null) return;
    setState(() {
      _companies = [...?_companies, company];
      _selected = company.id;
      _missing = false;
    });
  }

  Future<void> _save() async {
    final selected = _selected;
    if (selected == null) {
      setState(() => _missing = true);
      return;
    }
    setState(() {
      _busy = true;
      _failure = null;
    });
    try {
      await widget.api.linkFirstCompany(selected, widget.employee.id);
      if (mounted) Navigator.of(context).pop(true);
    } on ApiClientException catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _failure = e;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => JitanModal(
    width: 480,
    title: context.t(AdminTextKeys.employeeLinkCompany),
    body: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('${widget.employee.firstName ?? ''} ${widget.employee.lastName ?? ''}'.trim()),
        const SizedBox(height: 16),
        if (_companies != null) ...[
          JitanSelectField<int>(
            label: context.t(AdminTextKeys.employeeFieldCompanies),
            hintText: context.t(AdminTextKeys.employeeFieldCompaniesHint),
            options: [for (final c in _companies!) JitanSelectOption(value: c.id, label: c.name)],
            value: _selected,
            onChanged: _busy
                ? null
                : (id) => setState(() {
                    _selected = id;
                    _missing = false;
                  }),
            errorText: _missing ? context.t(AdminTextKeys.employeeAddMissingCompany) : null,
          ),
          TextButton(onPressed: _busy ? null : _create, child: Text(context.t(AdminTextKeys.employeeAddCreateCompany))),
        ] else if (_failure == null)
          const Center(child: CircularProgressIndicator()),
        if (_failure case final failure?) ...[
          JitanInlineError(title: context.t(failureTextKeysFor(failure).title), message: context.t(failureTextKeysFor(failure).message)),
          if (_companies == null) TextButton(onPressed: _load, child: Text(context.t(CommonTextKeys.retry))),
        ],
      ],
    ),
    leadingActions: [
      TextButton(onPressed: _busy ? null : () => Navigator.of(context).pop(false), child: Text(context.t(CommonTextKeys.cancel))),
    ],
    actions: [
      JitanPrimaryButton(label: context.t(AdminTextKeys.employeeLinkCompany), busy: _busy, onPressed: _companies == null ? null : _save),
    ],
  );
}
