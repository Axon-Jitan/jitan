import 'package:flutter/material.dart';
import 'package:jitan_api_client/jitan_api_client.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../../l10n/admin_text_keys.dart';
import 'temporary_qr_controller.dart';
import 'temporary_qr_panel.dart';

/// Whom a temporary QR is for, and in which company it is asked.
typedef QrEmployee = ({int companyId, int id, String code, String? firstName, String? lastName});

/// [details] as a [QrEmployee].
QrEmployee qrEmployeeOf(EmployeeDetails details) => (
  companyId: details.companyId,
  id: details.id,
  code: details.code,
  firstName: details.firstName,
  lastName: details.lastName,
);

/// Opens the temporary QR modal of [purpose] for [employee] and generates a
/// QR straight away: `true` when it closed because the employee finished
/// with it (they have a password now). [title] replaces the purpose's title
/// (Add employee's last step: "Pieter Olivia is added").
Future<bool> showTemporaryQrDialog(
  BuildContext context, {
  required EmployeesApi employeesApi,
  required QrEmployee employee,
  required TemporaryQrPurpose purpose,
  String? title,
  DateTime Function()? clock,
  Duration watchEvery = TemporaryQrController.defaultWatchEvery,
}) async =>
    await showJitanModal<bool>(
      context,
      builder: (_) => TemporaryQrDialog(
        employeesApi: employeesApi,
        employee: employee,
        purpose: purpose,
        title: title,
        clock: clock,
        watchEvery: watchEvery,
      ),
    ) ??
    false;

/// Figma "Recovery QR" (`1691:167`; "Onboarding QR" the same) and, once
/// the countdown ends, the same pop-up expired (`1532:1363`). HR and Admin
/// use the same modal. Add employee ends in it too (`1771:2`).
///
/// The QR is generated on demand, valid 10 minutes, single use; once
/// expired, "Make a new QR" replaces it (the previous one stops working). It is never stored in
/// MySQL and never shown as text. Once expired the code is no longer drawn.
/// The modal closes by itself when the employee has finished with it.
class TemporaryQrDialog extends StatefulWidget {
  const TemporaryQrDialog({
    super.key,
    required this.employeesApi,
    required this.employee,
    required this.purpose,
    this.title,
    this.clock,
    this.watchEvery = TemporaryQrController.defaultWatchEvery,
  });

  final EmployeesApi employeesApi;
  final QrEmployee employee;
  final TemporaryQrPurpose purpose;

  /// In place of the purpose's title.
  final String? title;
  final DateTime Function()? clock;
  final Duration watchEvery;

  @override
  State<TemporaryQrDialog> createState() => _TemporaryQrDialogState();
}

class _TemporaryQrDialogState extends State<TemporaryQrDialog> {
  late final _controller = TemporaryQrController(
    api: widget.employeesApi,
    companyId: widget.employee.companyId,
    userId: widget.employee.id,
    purpose: widget.purpose,
    clock: widget.clock,
    watchEvery: widget.watchEvery,
  )..addListener(_closeWhenUsed);

  bool get _recovery => widget.purpose == TemporaryQrPurpose.recovery;

  void _closeWhenUsed() {
    if (_controller.used && mounted) Navigator.of(context).pop(true);
  }

  @override
  void dispose() {
    _controller
      ..removeListener(_closeWhenUsed)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final employee = widget.employee;
    final fullName = [employee.firstName, employee.lastName].whereType<String>().join(' ');
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) => JitanModal(
        width: 460,
        title:
            widget.title ??
            context.t(_recovery ? AdminTextKeys.temporaryQrRecoveryTitle : AdminTextKeys.temporaryQrOnboardingTitle),
        subtitle: TemporaryQrPanel.instruction(
          context,
          widget.purpose,
          employee.firstName ?? (fullName.isEmpty ? employee.code : fullName),
        ),
        body: TemporaryQrPanel(
          controller: _controller,
          fullName: fullName,
          callName: employee.firstName ?? (fullName.isEmpty ? employee.code : fullName),
        ),
        actions: TemporaryQrPanel.actions(context, _controller, onDone: () => Navigator.of(context).pop()),
      ),
    );
  }
}
