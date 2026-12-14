import 'package:flutter/material.dart';
import 'package:jitan_api_client/jitan_api_client.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../l10n/admin_text_keys.dart';
import 'current_company.dart';

/// The company whose employees are listed, on the title line of Employees
/// (Figma `1682:2`): quiet words with a chevron, "PCA ⌄". A filter of the
/// list (product owner, 2026-10-21), one non-deleted company or "All
/// companies". Nothing is chosen for HR (§20: never silently pick the first
/// company).
class CompanySwitcher extends StatefulWidget {
  const CompanySwitcher({super.key, required this.companiesApi});

  final CompaniesApi companiesApi;

  @override
  State<CompanySwitcher> createState() => _CompanySwitcherState();
}

class _CompanySwitcherState extends State<CompanySwitcher> {
  List<CompanySummary>? _companies;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    try {
      final companies = await widget.companiesApi.listCompanies();
      if (mounted) setState(() => _companies = companies);
    } on ApiClientException {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final current = CurrentCompanyScope.of(context);
    final companies = _companies ?? const <CompanySummary>[];
    // Not loaded: one click tries again.
    if (_failed) {
      return TextButton(
        onPressed: _load,
        style: TextButton.styleFrom(foregroundColor: JitanColors.ink),
        child: Text(context.t(AdminTextKeys.employeeFilterCompanyFailed), style: JitanTextStyles.tableCellStrong),
      );
    }
    return JitanInlineSelect<int?>(
      hintText: context.t(AdminTextKeys.employeeFilterCompanyAll),
      value: current.company?.id,
      options: [
        if (_companies != null)
          JitanSelectOption(value: null, label: context.t(AdminTextKeys.employeeFilterCompanyAll)),
        for (final company in companies) JitanSelectOption(value: company.id, label: company.name),
      ],
      onChanged: _companies == null ? null : (id) => current.select(companies.where((c) => c.id == id).firstOrNull),
    );
  }
}
