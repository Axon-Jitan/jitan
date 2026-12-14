import 'package:flutter/material.dart';
import 'package:jitan_api_client/jitan_api_client.dart';
import 'package:jitan_core/jitan_core.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../common/api_failure_text.dart';
import '../companies/add_company_dialog.dart';
import '../groups/group_state_text.dart';
import '../l10n/admin_text_keys.dart';
import '../schedules/schedule_summary_text.dart';
import 'add_employee_controller.dart';
import 'phone_number_input_formatter.dart';
import 'temporary_qr/temporary_qr_controller.dart';
import 'temporary_qr/temporary_qr_panel.dart';

/// What Add employee ended with: the employee, and whether they already
/// finished setting up with the set-up QR.
typedef AddedEmployee = ({EmployeeSummary employee, bool setUp});

/// Opens Add employee. HR chooses the employee's companies under Work.
/// Completes with the created employee once HR is done, `null` when closed
/// before the employee was created.
Future<AddedEmployee?> showAddEmployeeDialog(
  BuildContext context, {
  required EmployeesApi employeesApi,
  required GroupsApi groupsApi,
  required CompaniesApi companiesApi,
  required SchedulesApi schedulesApi,
  int? initialCompanyId,
}) => showJitanSidePanel<AddedEmployee>(
  context,
  // A click beside the dialog must not throw away what HR entered.
  barrierDismissible: false,
  builder: (_) => AddEmployeeDialog(
    employeesApi: employeesApi,
    groupsApi: groupsApi,
    companiesApi: companiesApi,
    schedulesApi: schedulesApi,
    initialCompanyId: initialCompanyId,
  ),
);

/// Figma Add employee, one page (`1676:2`): Details and Work under their
/// headings, one "Add employee"; then Set up (`1634:654`).
///
/// Decided with the product owner: no "Employee type" under Details (it is
/// the group, chosen under Work); no default company until IT adds it
/// (GAP-03); the hours come from the groups chosen. Set up has no Back: the
/// employee exists; its QR closes the panel by itself once they are set up.
class AddEmployeeDialog extends StatefulWidget {
  const AddEmployeeDialog({
    super.key,
    required this.employeesApi,
    required this.groupsApi,
    required this.companiesApi,
    required this.schedulesApi,
    this.initialCompanyId,
  });

  final EmployeesApi employeesApi;
  final GroupsApi groupsApi;
  final CompaniesApi companiesApi;
  final SchedulesApi schedulesApi;

  /// Chosen under Work when the panel opens (opened from a company).
  final int? initialCompanyId;

  @override
  State<AddEmployeeDialog> createState() => _AddEmployeeDialogState();
}

class _AddEmployeeDialogState extends State<AddEmployeeDialog> {
  late final _controller = AddEmployeeController(
    employeesApi: widget.employeesApi,
    groupsApi: widget.groupsApi,
    companiesApi: widget.companiesApi,
    schedulesApi: widget.schedulesApi,
    initialCompanyId: widget.initialCompanyId,
  );

  final _firstName = TextEditingController();
  final _lastName = TextEditingController();
  final _code = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();

  /// The set-up QR, made once the employee exists.
  TemporaryQrController? _qr;

  @override
  void initState() {
    super.initState();
    // A message goes as soon as HR types in its field.
    for (final (field, name) in [
      (_firstName, CreateEmployeeRequest.fieldFirstName),
      (_lastName, CreateEmployeeRequest.fieldLastName),
      (_code, CreateEmployeeRequest.fieldCode),
      (_phone, CreateEmployeeRequest.fieldPhone),
      (_email, CreateEmployeeRequest.fieldEmail),
    ]) {
      field.addListener(() => _controller.clearError(name));
    }
    _controller.loadOptions();
  }

  @override
  void dispose() {
    _qr
      ?..removeListener(_closeWhenSetUp)
      ..dispose();
    _controller.dispose();
    for (final field in [_firstName, _lastName, _code, _phone, _email]) {
      field.dispose();
    }
    super.dispose();
  }

  void _create() => _controller.create((
    firstName: _firstName.text,
    lastName: _lastName.text,
    code: _code.text,
    phone: _phone.text,
    email: _email.text,
  ));

  TemporaryQrController _qrFor(EmployeeSummary created) => _qr ??= TemporaryQrController(
    api: widget.employeesApi,
    companyId: _controller.createdIn!,
    userId: created.id,
    purpose: TemporaryQrPurpose.onboarding,
  )..addListener(_closeWhenSetUp);

  void _closeWhenSetUp() {
    final created = _controller.created;
    if (_qr?.used == true && created != null && mounted) Navigator.of(context).pop((employee: created, setUp: true));
  }

  void _done() => Navigator.of(context).pop((employee: _controller.created!, setUp: false));

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _controller,
    builder: (context, _) {
      final c = _controller;
      final created = c.created;
      final failure = c.formFailure;
      if (created != null) return _setUp(context, created);
      return JitanSidePanel(
        onClose: c.submitting ? null : () => Navigator.of(context).pop(),
        title: context.t(AdminTextKeys.employeeAddTitle),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            JitanPanelSection(
              title: context.t(AdminTextKeys.employeeAddStepDetails),
              first: true,
              children: _details(context),
            ),
            JitanPanelSection(
              title: context.t(AdminTextKeys.employeeAddStepWork),
              divided: true,
              children: _work(context),
            ),
            if (failure != null) ...[
              const SizedBox(height: 16),
              Builder(
                builder: (context) {
                  final keys = failureTextKeysFor(failure);
                  return JitanInlineError(title: context.t(keys.title), message: context.t(keys.message));
                },
              ),
            ],
          ],
        ),
        // The bottom row as on a company (Figma `1676:2`): a thin line, then
        // Cancel and Add employee together at the right.
        footer: const Divider(height: 1, thickness: 1, color: JitanColors.inputBorder),
        actions: [
          JitanSecondaryButton(
            label: context.t(CommonTextKeys.cancel),
            onPressed: c.submitting ? null : () => Navigator.of(context).pop(),
          ),
          JitanPrimaryButton(
            label: context.t(AdminTextKeys.employeeAddAction),
            busy: c.submitting,
            onPressed: c.options is AssignmentOptionsLoaded ? _create : null,
          ),
        ],
      );
    },
  );

  /// Set up (`1634:654`): added; the onboarding QR, as in the QR pop-up.
  Widget _setUp(BuildContext context, EmployeeSummary created) {
    if (_controller.createdIn == null) {
      return JitanSidePanel(
        onClose: _done,
        title: context.t(AdminTextKeys.employeeAddTitle),
        body: Text(context.t(AdminTextKeys.employeeAddCompanyLater)),
        actions: [JitanPrimaryButton(label: context.t(AdminTextKeys.temporaryQrDone), onPressed: _done)],
      );
    }
    final qr = _qrFor(created);
    final fullName = [created.firstName, created.lastName].whereType<String>().join(' ');
    return ListenableBuilder(
      listenable: qr,
      builder: (context, _) => JitanSidePanel(
        // The employee exists now: closing is "Done", so the list shows them.
        onClose: _done,
        title: context.t(AdminTextKeys.employeeAddAdded, args: {'name': fullName.isEmpty ? created.code : fullName}),
        body: TemporaryQrPanel(
          controller: qr,
          fullName: fullName,
          callName: created.firstName ?? (fullName.isEmpty ? created.code : fullName),
          size: 208,
        ),
        leadingActions: TemporaryQrPanel.leadingActions(context, qr),
        actions: TemporaryQrPanel.actions(context, qr, onDone: _done),
      ),
    );
  }

  String? _error(String field) {
    final key = _controller.fieldErrors[field];
    if (key == null) return null;
    // A missing field says which one (Figma `1536:195`).
    return context.t(switch ((key, field)) {
      (AdminTextKeys.employeeFieldErrorRequired, CreateEmployeeRequest.fieldFirstName) =>
        AdminTextKeys.employeeFieldMissingFirstName,
      (AdminTextKeys.employeeFieldErrorRequired, CreateEmployeeRequest.fieldLastName) =>
        AdminTextKeys.employeeFieldMissingLastName,
      (AdminTextKeys.employeeFieldErrorRequired, CreateEmployeeRequest.fieldCode) =>
        AdminTextKeys.employeeFieldMissingCode,
      (AdminTextKeys.employeeFieldErrorRequired, CreateEmployeeRequest.fieldCompanyIds) =>
        AdminTextKeys.employeeAddMissingCompany,
      _ => key,
    });
  }

  /// Details: names, then code and phone, then email (phone and email optional).
  List<Widget> _details(BuildContext context) {
    final optional = context.t(AdminTextKeys.employeeFieldOptional);
    final firstName = JitanTextField(
      label: context.t(AdminTextKeys.employeeFieldFirstName),
      controller: _firstName,
      autofocus: true,
      errorText: _error(CreateEmployeeRequest.fieldFirstName),
    );
    final lastName = JitanTextField(
      label: context.t(AdminTextKeys.employeeFieldLastName),
      controller: _lastName,
      errorText: _error(CreateEmployeeRequest.fieldLastName),
    );
    final code = JitanTextField(
      label: context.t(AdminTextKeys.employeeFieldCode),
      hintText: context.t(AdminTextKeys.employeeFieldCodeHint),
      helperText: context.t(AdminTextKeys.employeeFieldCodeHelp),
      controller: _code,
      errorText: _error(CreateEmployeeRequest.fieldCode),
    );
    final phone = JitanTextField(
      label: context.t(AdminTextKeys.employeeFieldPhone),
      note: optional,
      hintText: context.t(AdminTextKeys.employeeFieldPhoneHint),
      controller: _phone,
      keyboardType: TextInputType.phone,
      inputFormatters: const [PhoneNumberInputFormatter()],
      errorText: _error(CreateEmployeeRequest.fieldPhone),
    );
    final email = JitanTextField(
      label: context.t(AdminTextKeys.employeeFieldEmail),
      note: optional,
      hintText: context.t(AdminTextKeys.employeeFieldEmailHint),
      controller: _email,
      keyboardType: TextInputType.emailAddress,
      textInputAction: TextInputAction.done,
      onSubmitted: (_) => _create(),
      errorText: _error(CreateEmployeeRequest.fieldEmail),
    );
    return [
      _pair(firstName, lastName),
      const SizedBox(height: 16),
      // No empty half beside the code: Phone stands there, Email takes the width.
      _pair(code, phone),
      const SizedBox(height: 16),
      email,
    ];
  }

  /// Two fields side by side (Figma `1536:2`); stacked on a phone.
  static Widget _pair(Widget a, Widget b) => LayoutBuilder(
    builder: (context, constraints) {
      if (constraints.maxWidth < _pairMinWidth) {
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 16, children: [a, b]);
      }
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 16,
        children: [
          Expanded(child: a),
          Expanded(child: b),
        ],
      );
    },
  );

  /// Below this, the pairs stack (a phone).
  static const _pairMinWidth = 420.0;

  Future<void> _createCompany(List<CompanySummary> companies) async {
    final company = await showAddCompanyDialog(context, api: widget.companiesApi, companies: companies);
    if (!mounted || company == null) return;
    _controller.selectCreatedCompany(company);
  }

  /// Work: companies and groups; the hours follow the groups.
  List<Widget> _work(BuildContext context) {
    final c = _controller;
    return switch (c.options) {
      AssignmentOptionsLoading() => [GroupStateText(context.t(AdminTextKeys.employeeAddLoading))],
      AssignmentOptionsFailed() => [
        GroupStateText(context.t(AdminTextKeys.groupsPickerLoadFailed), onRetry: c.loadOptions),
      ],
      AssignmentOptionsLoaded(:final companies, :final groups) => [
        JitanMultiSelectField<int>(
          label: context.t(AdminTextKeys.employeeFieldCompanies),
          hintText: context.t(AdminTextKeys.employeeFieldCompaniesHint),
          options: [for (final company in companies) JitanSelectOption(value: company.id, label: company.name)],
          values: c.companyIds,
          errorText: _error(CreateEmployeeRequest.fieldCompanyIds),
          onChanged: c.submitting ? null : c.setCompanies,
        ),
        // One quiet line to a new company, not a red word.
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                context.t(AdminTextKeys.employeeAddCompanyMissing),
                style: JitanTextStyles.tableCell.copyWith(fontSize: 13, color: JitanColors.inkMuted),
              ),
              TextButton(
                onPressed: c.submitting ? null : () => _createCompany(companies),
                style: TextButton.styleFrom(
                  foregroundColor: JitanColors.ink,
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  minimumSize: const Size(0, 28),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text(
                  context.t(AdminTextKeys.employeeAddCompanyAdd),
                  style: JitanTextStyles.tableCellStrong.copyWith(fontSize: 13),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        JitanMultiSelectField<int>(
          label: context.t(AdminTextKeys.employeeFieldGroups),
          hintText: context.t(AdminTextKeys.employeeFieldGroupsHint),
          options: [for (final group in groups) JitanSelectOption(value: group.id, label: group.name)],
          values: c.groupIds,
          errorText: _error(CreateEmployeeRequest.fieldGroupIds),
          onChanged: c.submitting ? null : c.setGroups,
        ),
        ..._hours(context),
      ],
    };
  }

  /// Nothing before a group is chosen; then the hours they give, plainly
  /// when there is one, a choice when several groups have hours.
  List<Widget> _hours(BuildContext context) {
    final c = _controller;
    if (c.groupIds.isEmpty) return const [];
    final choices = c.scheduleChoices;
    String hoursOf(GroupSchedule s) => context.t(
      AdminTextKeys.employeeAddHoursFrom,
      args: {'hours': workHoursDaysSummary(TranslationScope.of(context), s.variants.single), 'group': s.group.name},
    );
    if (choices.length > 1) {
      return [
        const SizedBox(height: 16),
        JitanSelectField<int>(
          label: context.t(AdminTextKeys.employeeAddHoursChoose),
          hintText: context.t(AdminTextKeys.employeeFieldScheduleChoose),
          value: c.scheduleGroupId,
          options: [for (final s in choices) JitanSelectOption(value: s.group.id, label: hoursOf(s))],
          errorText: _error(CreateEmployeeRequest.fieldScheduleGroupId),
          onChanged: c.submitting ? null : c.setScheduleGroup,
        ),
      ];
    }
    return [
      const SizedBox(height: 16),
      DecoratedBox(
        decoration: BoxDecoration(color: JitanColors.tableHeader, borderRadius: BorderRadius.circular(14)),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              Text(
                context.t(AdminTextKeys.employeeAddHours),
                style: JitanTextStyles.tableCell.copyWith(color: JitanColors.inkMuted),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Text(
                  choices.isEmpty ? context.t(AdminTextKeys.employeeAddHoursNone) : hoursOf(choices.single),
                  textAlign: TextAlign.end,
                  style: choices.isEmpty
                      ? JitanTextStyles.tableCell.copyWith(color: JitanColors.inkMuted)
                      : JitanTextStyles.tableCellStrong,
                ),
              ),
            ],
          ),
        ),
      ),
    ];
  }
}
