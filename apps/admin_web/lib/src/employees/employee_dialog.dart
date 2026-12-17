import 'package:flutter/material.dart';
import 'package:jitan_api_client/jitan_api_client.dart';
import 'package:jitan_core/jitan_core.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../common/api_failure_text.dart';
import '../l10n/admin_text_keys.dart';
import '../schedules/schedule_summary_text.dart';
import 'birthday_text.dart';
import 'employee_standing.dart';

/// What HR chose in an employee's pop-up; the Employees page carries it out.
enum EmployeeChoice { assignments, resetAccess, setUpQr, deactivate, reactivate }

/// Opens an employee (Figma `1687:2`, not set up yet `1687:256`, inactive
/// `1687:510`): what HR chose, with the employee's details, or `null` when
/// closed.
Future<(EmployeeChoice, EmployeeDetails)?> showEmployeeDialog(
  BuildContext context, {
  required EmployeesApi api,
  required EmployeeSummary employee,
  required int companyId,
  required List<CompanySummary> companies,
}) => showJitanSidePanel<(EmployeeChoice, EmployeeDetails)>(
  context,
  builder: (_) => EmployeeDialog(api: api, employee: employee, companyId: companyId, companies: companies),
);

/// An employee in a side panel, in the look of a company: who they are on
/// thin lines (what is missing said quietly, not as a dash), then the actions
/// that apply to them, and Deactivate in its own block that says what it
/// does. Only the action that fits the account shows: Reset account access
/// once it is set up, the onboarding QR before (the recovery QR after a
/// reset). An inactive employee shows no actions: that it is inactive comes
/// first, with Reactivate.
class EmployeeDialog extends StatefulWidget {
  const EmployeeDialog({
    super.key,
    required this.api,
    required this.employee,
    required this.companyId,
    required this.companies,
  });

  final EmployeesApi api;
  final EmployeeSummary employee;

  /// The company the details are asked through: the one HR filters on, or
  /// one of the employee's (HR may open any company in V1; the answer is
  /// the same person).
  final int companyId;

  /// Every company, to name the employee's.
  final List<CompanySummary> companies;

  @override
  State<EmployeeDialog> createState() => _EmployeeDialogState();
}

class _EmployeeDialogState extends State<EmployeeDialog> {
  EmployeeDetails? _details;
  ApiClientException? _failure;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _failure = null);
    try {
      final details = await widget.api.details(widget.companyId, widget.employee.id);
      if (mounted) setState(() => _details = details);
    } on ApiClientException catch (failure) {
      if (mounted) setState(() => _failure = failure);
    }
  }

  void _choose(EmployeeChoice choice) => Navigator.of(context).pop((choice, _details!));

  @override
  Widget build(BuildContext context) {
    final employee = widget.employee;
    final standing = EmployeeStanding.ofSummary(employee);
    final name = [employee.firstName, employee.lastName].whereType<String>().join(' ');
    final details = _details;
    return JitanSidePanel(
      onClose: () => Navigator.of(context).pop(),
      leading: JitanInitials.person(
        [employee.firstName, employee.lastName],
        fallback: employee.code,
        size: 44,
        faded: !employee.isActive,
      ),
      title: name.isEmpty ? employee.code : name,
      subtitle: '${employee.code} · ${standing.label(context)}',
      body: switch ((details, _failure)) {
        (final details?, _) => _content(context, details),
        (_, final failure?) => _error(context, failure),
        _ => SizedBox(height: 240, child: JitanLoadingState(label: context.t(AdminTextKeys.employeeLoading))),
      },
      // A thin line above the bottom row.
      footer: const Divider(height: 1, thickness: 1, color: JitanColors.inputBorder),
      actions: [
        JitanSecondaryButton(
          label: context.t(AdminTextKeys.employeeClose),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }

  Widget _content(BuildContext context, EmployeeDetails details) {
    final employee = widget.employee;
    final t = TranslationScope.of(context);
    final companies = [
      for (final c in widget.companies)
        if (employee.companyIds.contains(c.id)) c.name,
    ];
    final schedule = switch (employee.schedule) {
      final schedule? when schedule.workDays.isNotEmpty => workHoursDaysSummary(t, schedule),
      _ => null,
    };
    final setUp = details.isActivated;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Inactive: that first, with the way back.
        if (!employee.isActive) ...[_activeBlock(context), const SizedBox(height: 20)],
        _fact(
          context.t(AdminTextKeys.employeeFactCompanies),
          companies.isEmpty ? null : companies.join(', '),
          context.t(CommonTextKeys.valueUnavailable),
        ),
        _fact(
          context.t(AdminTextKeys.employeeFactType),
          employee.groups.isEmpty ? null : employee.groups.join(', '),
          context.t(AdminTextKeys.employeeFactNoGroup),
        ),
        _fact(context.t(AdminTextKeys.employeeFactSchedule), schedule, context.t(AdminTextKeys.employeeFactNoSchedule)),
        _fact(context.t(AdminTextKeys.employeeFactPhone), details.phone, context.t(AdminTextKeys.employeeFactNoPhone)),
        // Under Phone, only when HR entered one (Figma `1773:223`).
        if (details.birthday case final birthday?)
          _fact(
            context.t(AdminTextKeys.employeeFieldBirthday),
            BirthdayText(
              monthNames: [for (final key in CommonTextKeys.monthLong) context.t(key)],
              shortMonthNames: [for (final key in CommonTextKeys.monthShort) context.t(key)],
            ).format(birthday),
            '',
          ),
        _fact(
          context.t(AdminTextKeys.employeeFactAccount),
          context.t(setUp ? AdminTextKeys.employeeSetUp : AdminTextKeys.employeeNotSetUp),
          '',
          color: setUp ? null : JitanColors.warning,
        ),
        if (employee.isActive) ...[
          const SizedBox(height: 28),
          _link(context.t(AdminTextKeys.employeeAssignments), () => _choose(EmployeeChoice.assignments)),
          if (setUp)
            _link(context.t(AdminTextKeys.employeeResetAccess), () => _choose(EmployeeChoice.resetAccess))
          else
            _link(
              // After Reset account access the recovery QR applies;
              // onboarding is only for an account that never had a
              // password (server rule).
              context.t(
                details.accessResetPending ? AdminTextKeys.employeeShowRecoveryQr : AdminTextKeys.employeeShowSetUpQr,
              ),
              () => _choose(EmployeeChoice.setUpQr),
            ),
          const SizedBox(height: 32),
          _activeBlock(context),
        ],
      ],
    );
  }

  static const _line = BoxDecoration(
    border: Border(bottom: BorderSide(color: JitanColors.inputBorder)),
  );

  /// A fact on a thin line; what is missing is said quietly in [missing].
  Widget _fact(String label, String? value, String missing, {Color? color}) => Container(
    height: 46,
    decoration: _line,
    child: Row(
      children: [
        Text(label, style: JitanTextStyles.tableCell.copyWith(color: JitanColors.inkMuted)),
        const SizedBox(width: 16),
        Expanded(
          child: Text(
            value ?? missing,
            textAlign: TextAlign.end,
            overflow: TextOverflow.ellipsis,
            style: value == null
                ? JitanTextStyles.tableCell.copyWith(color: JitanColors.disabledText)
                : JitanTextStyles.tableCell.copyWith(fontWeight: FontWeight.w500, color: color),
          ),
        ),
      ],
    ),
  );

  Widget _link(String label, VoidCallback onTap) => Semantics(
    button: true,
    child: InkWell(
      onTap: onTap,
      child: Container(
        height: 50,
        decoration: _line,
        child: Row(
          children: [
            Expanded(
              child: Text(label, style: JitanTextStyles.tableCell.copyWith(fontWeight: FontWeight.w500)),
            ),
            const Icon(Icons.chevron_right, size: 18, color: JitanColors.inkMuted),
          ],
        ),
      ),
    ),
  );

  /// Active: Deactivate in its own block, with what it does. Inactive: that
  /// it is, in a calm band with Reactivate (as on a company).
  Widget _activeBlock(BuildContext context) {
    final employee = widget.employee;
    final active = employee.isActive;
    final colour = active ? JitanColors.errorStrong : JitanColors.ink;
    final args = {'name': employee.firstName ?? employee.code};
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
                  context.t(active ? AdminTextKeys.employeeDeactivateHeading : AdminTextKeys.employeeInactiveTitle),
                  style: JitanTextStyles.tableCellStrong,
                ),
                Text(
                  context.t(
                    active ? AdminTextKeys.employeeDeactivateNote : AdminTextKeys.employeeInactiveNote,
                    args: args,
                  ),
                  style: JitanTextStyles.tableCell.copyWith(fontSize: 12, color: JitanColors.inkMuted),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          OutlinedButton(
            onPressed: () => _choose(active ? EmployeeChoice.deactivate : EmployeeChoice.reactivate),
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
              context.t(active ? AdminTextKeys.employeeDeactivate : AdminTextKeys.employeeReactivate),
              style: JitanTextStyles.tableCell.copyWith(fontSize: 13, fontWeight: FontWeight.w600, color: colour),
            ),
          ),
        ],
      ),
    );
  }

  Widget _error(BuildContext context, ApiClientException failure) {
    final keys = failureTextKeysFor(failure);
    return SizedBox(
      height: 240,
      child: JitanErrorState(
        title: context.t(keys.title),
        message: context.t(keys.message),
        retryLabel: context.t(CommonTextKeys.retry),
        onRetry: _load,
      ),
    );
  }
}
