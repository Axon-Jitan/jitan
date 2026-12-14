import 'package:flutter/material.dart';
import 'package:jitan_api_client/jitan_api_client.dart';
import 'package:jitan_core/jitan_core.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../common/api_failure_text.dart';
import '../l10n/admin_text_keys.dart';

/// Asks HR/Admin to confirm taking [employee] out of [company] and does it
/// (Figma `1673:4`). `true` once the server confirmed.
Future<bool> showRemoveFromCompanyDialog(
  BuildContext context, {
  required EmployeeAssignmentsApi api,
  required CompanySummary company,
  required EmployeeSummary employee,
}) async =>
    await showJitanModal<bool>(
      context,
      builder: (_) => RemoveFromCompanyDialog(api: api, company: company, employee: employee),
    ) ??
    false;

/// The same question and words as on the employee ("Take … out of …?"). On
/// the server it is a soft delete, audited; adding the company again brings
/// it back.
///
/// The server takes an employee out of a company only through another
/// company of theirs, so one always remains. Someone who works only for
/// this company is therefore not taken out: the pop-up says what to do
/// instead.
class RemoveFromCompanyDialog extends StatefulWidget {
  const RemoveFromCompanyDialog({super.key, required this.api, required this.company, required this.employee});

  final EmployeeAssignmentsApi api;
  final CompanySummary company;
  final EmployeeSummary employee;

  @override
  State<RemoveFromCompanyDialog> createState() => _RemoveFromCompanyDialogState();
}

class _RemoveFromCompanyDialogState extends State<RemoveFromCompanyDialog> {
  bool _busy = false;
  bool _onlyCompany = false;
  ApiClientException? _failure;

  Future<void> _remove() async {
    setState(() {
      _busy = true;
      _failure = null;
    });
    final company = widget.company.id;
    final employee = widget.employee.id;
    try {
      final theirs = await widget.api.options(company, employee, AssignmentKind.companies);
      final other = theirs.options.where((option) => option.isAssigned && option.id != company).firstOrNull;
      if (other == null) {
        if (mounted) {
          setState(() {
            _busy = false;
            _onlyCompany = true;
          });
        }
        return;
      }
      await widget.api.remove(other.id, employee, AssignmentKind.companies, company);
      if (mounted) Navigator.of(context).pop(true);
    } on ApiClientException catch (failure) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _failure = failure;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final failure = _failure;
    final args = {'name': widget.employee.firstName ?? widget.employee.code, 'what': widget.company.name};
    return JitanModal(
      width: 440,
      title: context.t(AdminTextKeys.removeAssignmentTitle, args: args),
      // Their only company: what to do instead, in place of what happens.
      subtitle: context.t(
        _onlyCompany ? AdminTextKeys.companyOnlyCompany : AdminTextKeys.removeCompanyText,
        args: args,
      ),
      body: failure == null
          ? null
          : JitanInlineError(
              title: context.t(failureTextKeysFor(failure).title),
              message: context.t(failureTextKeysFor(failure).message),
            ),
      actions: [
        Wrap(
          alignment: WrapAlignment.end,
          spacing: 12,
          runSpacing: 10,
          children: [
            JitanSecondaryButton(
              label: context.t(CommonTextKeys.cancel),
              onPressed: _busy ? null : () => Navigator.of(context).pop(false),
            ),
            JitanPrimaryButton(
              label: context.t(AdminTextKeys.removeAssignmentConfirm),
              color: JitanColors.errorStrong,
              busy: _busy,
              onPressed: _busy || _onlyCompany ? null : _remove,
            ),
          ],
        ),
      ],
    );
  }
}
