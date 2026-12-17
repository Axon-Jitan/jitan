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
import 'birthday_text.dart';
import 'phone_number_input_formatter.dart';
import 'temporary_qr/temporary_qr_dialog.dart';

/// What Add employee ended with: the employee, and whether they already
/// finished setting up with the set-up QR.
typedef AddedEmployee = ({EmployeeSummary employee, bool setUp});

/// The panel's outcome: the employee, and the company they can be set up
/// in (`null` when they are in none yet).
typedef _Created = ({EmployeeSummary employee, int? companyId});

/// Opens Add employee. HR chooses the employee's companies under Work.
/// Once the employee is created the panel closes and their onboarding QR
/// opens in the QR pop-up (Figma `1771:2`), titled "… is added". Completes
/// with the employee once HR is done, `null` when closed before the
/// employee was created.
Future<AddedEmployee?> showAddEmployeeDialog(
  BuildContext context, {
  required EmployeesApi employeesApi,
  required GroupsApi groupsApi,
  required CompaniesApi companiesApi,
  required SchedulesApi schedulesApi,
  int? initialCompanyId,
  bool birthdays = false,
}) async {
  final created = await showJitanSidePanel<_Created>(
    context,
    // A click beside the dialog must not throw away what HR entered.
    barrierDismissible: false,
    builder: (_) => AddEmployeeDialog(
      employeesApi: employeesApi,
      groupsApi: groupsApi,
      companiesApi: companiesApi,
      schedulesApi: schedulesApi,
      initialCompanyId: initialCompanyId,
      birthdays: birthdays,
    ),
  );
  if (created == null) return null;
  final (:employee, :companyId) = created;
  if (companyId == null || !context.mounted) return (employee: employee, setUp: false);
  final fullName = [employee.firstName, employee.lastName].whereType<String>().join(' ');
  final setUp = await showTemporaryQrDialog(
    context,
    employeesApi: employeesApi,
    employee: (
      companyId: companyId,
      id: employee.id,
      code: employee.code,
      firstName: employee.firstName,
      lastName: employee.lastName,
    ),
    purpose: TemporaryQrPurpose.onboarding,
    title: context.t(AdminTextKeys.employeeAddAdded, args: {'name': fullName.isEmpty ? employee.code : fullName}),
  );
  return (employee: employee, setUp: setUp);
}

/// Figma Add employee, one page (`1679:2`): Details and Work under their
/// headings, one "Add employee". Once created, the panel closes with the
/// employee and [showAddEmployeeDialog] shows their QR in a pop-up.
///
/// Decided with the product owner: no "Employee type" under Details (it is
/// the group, chosen under Work); no default company until IT adds it
/// (GAP-03); the hours come from the groups chosen.
class AddEmployeeDialog extends StatefulWidget {
  const AddEmployeeDialog({
    super.key,
    required this.employeesApi,
    required this.groupsApi,
    required this.companiesApi,
    required this.schedulesApi,
    this.initialCompanyId,
    this.birthdays = false,
  });

  final EmployeesApi employeesApi;
  final GroupsApi groupsApi;
  final CompaniesApi companiesApi;
  final SchedulesApi schedulesApi;

  /// Chosen under Work when the panel opens (opened from a company).
  final int? initialCompanyId;

  /// The server keeps birthdays (GAP-17): Birthday stands beside Email
  /// (Figma `1773:2`).
  final bool birthdays;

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
  final _birthday = TextEditingController();
  final _birthdayFocus = FocusNode();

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
      (_birthday, CreateEmployeeRequest.fieldBirthday),
    ]) {
      field.addListener(() => _controller.clearError(name));
    }
    // Leaving the field tidies what HR typed: "14 mar" becomes "14 March".
    _birthdayFocus.addListener(() {
      if (!_birthdayFocus.hasFocus) _tidyBirthday();
    });
    _controller.loadOptions();
  }

  @override
  void dispose() {
    _controller.dispose();
    for (final field in [_firstName, _lastName, _code, _phone, _email, _birthday]) {
      field.dispose();
    }
    _birthdayFocus.dispose();
    super.dispose();
  }

  BirthdayText get _birthdayText => BirthdayText(
    monthNames: [for (final key in CommonTextKeys.monthLong) context.t(key)],
    shortMonthNames: [for (final key in CommonTextKeys.monthShort) context.t(key)],
  );

  void _tidyBirthday() {
    if (!mounted) return;
    final birthday = _birthdayText.parse(_birthday.text);
    if (birthday == null) return;
    final tidy = _birthdayText.format(birthday);
    if (tidy != _birthday.text) _birthday.value = TextEditingValue(text: tidy, selection: TextSelection.collapsed(offset: tidy.length));
  }

  /// Created in a company: the panel closes and the QR pop-up follows.
  Future<void> _create() async {
    _tidyBirthday();
    await _controller.create(
      (
        firstName: _firstName.text,
        lastName: _lastName.text,
        code: _code.text,
        phone: _phone.text,
        email: _email.text,
      ),
      birthday: widget.birthdays ? _birthdayText.read(_birthday.text) : (birthday: null, valid: true),
    );
    final created = _controller.created;
    final companyId = _controller.createdIn;
    if (mounted && created != null && companyId != null) {
      Navigator.of(context).pop<_Created>((employee: created, companyId: companyId));
    }
  }

  void _done() => Navigator.of(context).pop<_Created>((employee: _controller.created!, companyId: null));

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _controller,
    builder: (context, _) {
      final c = _controller;
      final created = c.created;
      final failure = c.formFailure;
      // In a company the panel closes at once (see [_create]); in none, it says so.
      if (created != null && c.createdIn == null) return _setUp(context, created);
      return JitanSidePanel(
        onClose: c.submitting ? null : () => Navigator.of(context).pop(),
        title: context.t(AdminTextKeys.employeeAddTitle),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // No headings and no line (Figma `1679:2`): the title says what
            // this is, and room alone sets the person apart from their work.
            ..._details(context),
            const SizedBox(height: 36),
            ..._work(context),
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

  /// Added, but in no company yet, so there is no QR to show.
  Widget _setUp(BuildContext context, EmployeeSummary created) => JitanSidePanel(
    onClose: _done,
    title: context.t(AdminTextKeys.employeeAddTitle),
    body: Text(context.t(AdminTextKeys.employeeAddCompanyLater)),
    actions: [JitanPrimaryButton(label: context.t(AdminTextKeys.temporaryQrDone), onPressed: _done)],
  );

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

  /// Details: names, then code and phone, then email and birthday (phone,
  /// email and birthday optional).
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
      // What it is for, as quiet as "Optional"; no example in the field.
      note: context.t(AdminTextKeys.employeeFieldCodeHelp),
      controller: _code,
      errorText: _error(CreateEmployeeRequest.fieldCode),
    );
    final phone = JitanTextField(
      label: context.t(AdminTextKeys.employeeFieldPhone),
      note: optional,
      controller: _phone,
      keyboardType: TextInputType.phone,
      inputFormatters: const [PhoneNumberInputFormatter()],
      errorText: _error(CreateEmployeeRequest.fieldPhone),
    );
    final email = JitanTextField(
      label: context.t(AdminTextKeys.employeeFieldEmail),
      note: optional,
      controller: _email,
      keyboardType: TextInputType.emailAddress,
      textInputAction: widget.birthdays ? TextInputAction.next : TextInputAction.done,
      onSubmitted: widget.birthdays ? null : (_) => _create(),
      errorText: _error(CreateEmployeeRequest.fieldEmail),
    );
    return [
      _pair(firstName, lastName),
      const SizedBox(height: 16),
      // No empty half beside the code: Phone stands there, Email takes the width.
      _pair(code, phone),
      const SizedBox(height: 16),
      if (widget.birthdays)
        _pair(
          email,
          JitanTextField(
            label: context.t(AdminTextKeys.employeeFieldBirthday),
            note: optional,
            controller: _birthday,
            focusNode: _birthdayFocus,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _create(),
            errorText: _error(CreateEmployeeRequest.fieldBirthday),
          ),
        )
      else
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
          // A company that is not in the list yet: its last row.
          actionLabel: context.t(AdminTextKeys.employeeAddCompanyAdd),
          onAction: c.submitting ? null : () => _createCompany(companies),
        ),
        const SizedBox(height: 16),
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
