import 'package:flutter/foundation.dart';
import 'package:jitan_api_client/jitan_api_client.dart';
import 'package:jitan_models/jitan_models.dart';

import '../l10n/admin_text_keys.dart';

/// The employee's details, as typed.
typedef NewEmployeeInput = ({String firstName, String lastName, String code, String phone, String email});

/// The birthday as read from its field: `valid` is false when something was
/// typed that is no day and month.
typedef BirthdayInput = ({Birthday? birthday, bool valid});

/// The Work choices, loaded from the server.
sealed class AssignmentOptions {
  const AssignmentOptions();
}

class AssignmentOptionsLoading extends AssignmentOptions {
  const AssignmentOptionsLoading();
}

class AssignmentOptionsLoaded extends AssignmentOptions {
  const AssignmentOptionsLoaded({required this.companies, required this.groups, required this.schedules});

  final List<CompanySummary> companies;
  final List<GroupSummary> groups;

  /// Each group's schedule, by group ID (only groups that have hours).
  final Map<int, GroupSchedule> schedules;
}

class AssignmentOptionsFailed extends AssignmentOptions {
  const AssignmentOptionsFailed(this.failure);

  final ApiClientException failure;
}

/// Add employee, one page (Figma `1634:435`): the employee's details and
/// their companies, groups and work hours, checked together by one "Add
/// employee" (`POST /companies/{id}/employees`, one transaction); then the
/// set-up screen (`1634:654`) shows a temporary onboarding QR for them.
///
/// Client checks are only for quick feedback; the server validates again
/// and is the authority (ENGINEERING_RULES §19). Server errors land on the
/// field they concern.
class AddEmployeeController extends ChangeNotifier {
  AddEmployeeController({
    required this._employeesApi,
    required this._groupsApi,
    required this._companiesApi,
    required this._schedulesApi,
    this._initialCompanyId,
  });

  final EmployeesApi _employeesApi;
  final GroupsApi _groupsApi;
  final CompaniesApi _companiesApi;
  final SchedulesApi _schedulesApi;

  /// Add employee opened from a company (Figma `1672:2`): that company is
  /// chosen once the choices are loaded, if it can be chosen; HR can still
  /// change it.
  int? _initialCompanyId;

  /// The company the employee was created through (the first chosen; they
  /// are added to every chosen company alike); the set-up QR is asked there.
  int? _createdIn;
  int? get createdIn => _createdIn;

  static final _emailShape = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  AssignmentOptions _options = const AssignmentOptionsLoading();
  AssignmentOptions get options => _options;

  /// The employee's companies: HR's choice, starting empty. The
  /// Employees "Current company" only filters the list and never chooses
  /// for Add employee (product owner, 2026-10-21).
  List<int> _companyIds = const [];
  List<int> get companyIds => _companyIds;

  List<int> _groupIds = const [];
  List<int> get groupIds => _groupIds;

  int? _scheduleGroupId;

  bool _submitting = false;
  bool get submitting => _submitting;

  /// Field name (`CreateEmployeeRequest.field…`) → translation key.
  Map<String, String> _fieldErrors = const {};
  Map<String, String> get fieldErrors => _fieldErrors;

  /// A failure not tied to one field (network, server, …).
  ApiClientException? _formFailure;
  ApiClientException? get formFailure => _formFailure;

  EmployeeSummary? _created;
  EmployeeSummary? get created => _created;

  bool _disposed = false;

  /// The groups chosen that have work hours: the "Work schedule"
  /// choices (product owner, 2026-10-21: only the employee's own groups).
  List<GroupSchedule> get scheduleChoices => switch (_options) {
    AssignmentOptionsLoaded(:final schedules) => [for (final id in _groupIds) ?schedules[id]],
    _ => const [],
  };

  /// The chosen work schedule's group: HR's choice, or the only choice.
  int? get scheduleGroupId {
    final choices = scheduleChoices;
    if (choices.any((s) => s.group.id == _scheduleGroupId)) return _scheduleGroupId;
    return choices.length == 1 ? choices.single.group.id : null;
  }

  /// Companies, groups and the groups' schedules for Work, loaded when the
  /// panel opens.
  Future<void> loadOptions() async {
    _options = const AssignmentOptionsLoading();
    _notify();
    try {
      final companies = await _companiesApi.listCompanies();
      final groups = await _groupsApi.listGroups();
      final schedules = await _schedulesApi.groupSchedules();
      _options = AssignmentOptionsLoaded(
        // Only active companies can be chosen (a pick-list shows active rows).
        companies: [
          for (final company in companies)
            if (company.isActive) company,
        ],
        groups: groups,
        schedules: {
          for (final s in schedules)
            if (s.status == GroupScheduleStatus.configured && s.variants.length == 1) s.group.id: s,
        },
      );
      if (_initialCompanyId case final id? when companies.any((c) => c.id == id && c.isActive)) {
        _companyIds = List.unmodifiable([id]);
      }
      _initialCompanyId = null;
    } on ApiClientException catch (failure) {
      _options = AssignmentOptionsFailed(failure);
    }
    _notify();
  }

  void setCompanies(List<int> ids) => _change(() => _companyIds = List.unmodifiable(ids));

  /// Keep the employee draft and other choices when a company is created
  /// inside the wizard. Select the server-confirmed company immediately.
  void selectCreatedCompany(CompanySummary company) {
    final options = _options;
    if (_disposed || _submitting || options is! AssignmentOptionsLoaded || !company.isActive) return;
    _options = AssignmentOptionsLoaded(
      companies: [
        for (final existing in options.companies)
          if (existing.id != company.id) existing,
        company,
      ],
      groups: options.groups,
      schedules: options.schedules,
    );
    setCompanies({..._companyIds, company.id}.toList());
    clearError(CreateEmployeeRequest.fieldCompanyIds);
  }

  void setGroups(List<int> ids) => _change(() => _groupIds = List.unmodifiable(ids));

  void setScheduleGroup(int? groupId) => _change(() => _scheduleGroupId = groupId);

  /// Checks the details, then creates the employee; the set-up screen
  /// shows their onboarding QR. Every problem is marked next to its field.
  Future<void> create(NewEmployeeInput input, {BirthdayInput birthday = (birthday: null, valid: true)}) async {
    if (_submitting || _created != null || _options is! AssignmentOptionsLoaded) return;
    final invalid = {
      CreateEmployeeRequest.fieldFirstName: ?_check(input.firstName, CreateEmployeeRequest.maxFirstNameLength),
      CreateEmployeeRequest.fieldLastName: ?_check(input.lastName, CreateEmployeeRequest.maxLastNameLength),
      CreateEmployeeRequest.fieldCode: ?_check(input.code, CreateEmployeeRequest.maxCodeLength),
      CreateEmployeeRequest.fieldPhone: ?_checkPhone(input.phone),
      CreateEmployeeRequest.fieldEmail: ?_checkEmail(input.email),
      if (!birthday.valid) CreateEmployeeRequest.fieldBirthday: AdminTextKeys.employeeFieldErrorBirthday,
    };
    _formFailure = null;
    _fieldErrors = invalid;
    if (invalid.isNotEmpty) {
      _notify();
      return;
    }
    final through = _companyIds.firstOrNull;
    _submitting = true;
    _notify();
    try {
      _created = await _employeesApi.create(
        through,
        CreateEmployeeRequest(
          firstName: input.firstName.trim(),
          lastName: input.lastName.trim(),
          code: input.code.trim(),
          phone: _blankToNull(input.phone) == null ? null : PhoneNumbers.check(input.phone).formatted,
          email: _blankToNull(input.email),
          companyIds: _companyIds,
          groupIds: _groupIds,
          scheduleGroupId: scheduleGroupId,
          birthday: birthday.birthday,
        ),
      );
      _createdIn = through;
    } on ApiClientException catch (failure) {
      _refused(input, failure);
    } finally {
      _submitting = false;
      _notify();
    }
  }

  /// HR typed in [field]: its message goes, the others stay (Figma `1536:195`).
  void clearError(String field) {
    if (!_fieldErrors.containsKey(field)) return;
    _fieldErrors = {
      for (final MapEntry(:key, :value) in _fieldErrors.entries)
        if (key != field) key: value,
    };
    _notify();
  }

  /// Marks the field a refusal is about.
  void _refused(NewEmployeeInput input, ApiClientException failure) {
    final error = failure.error;
    final field = error?.field;
    if (error?.code == ApiErrorCode.duplicateEmployeeCode) {
      _fieldErrors = {CreateEmployeeRequest.fieldCode: AdminTextKeys.employeeFieldErrorDuplicateCode};
    } else if (error?.code == ApiErrorCode.validationFailed && field != null) {
      final isDetail = const {
        CreateEmployeeRequest.fieldFirstName,
        CreateEmployeeRequest.fieldLastName,
        CreateEmployeeRequest.fieldCode,
        CreateEmployeeRequest.fieldPhone,
        CreateEmployeeRequest.fieldEmail,
      }.contains(field);
      _fieldErrors = {
        field: switch (field) {
          CreateEmployeeRequest.fieldEmail => AdminTextKeys.employeeFieldErrorEmail,
          CreateEmployeeRequest.fieldPhone => AdminTextKeys.employeeFieldErrorPhoneInvalid,
          CreateEmployeeRequest.fieldBirthday => AdminTextKeys.employeeFieldErrorBirthday,
          CreateEmployeeRequest.fieldCompanyIds ||
          CreateEmployeeRequest.fieldGroupIds ||
          CreateEmployeeRequest.fieldScheduleGroupId => AdminTextKeys.employeeFieldErrorUnavailable,
          _ when isDetail && _isBlank(input, field) => AdminTextKeys.employeeFieldErrorRequired,
          _ => AdminTextKeys.employeeFieldErrorTooLong,
        },
      };
    } else {
      _formFailure = failure;
    }
  }

  static bool _isBlank(NewEmployeeInput input, String field) => switch (field) {
    CreateEmployeeRequest.fieldFirstName => input.firstName.trim().isEmpty,
    CreateEmployeeRequest.fieldLastName => input.lastName.trim().isEmpty,
    CreateEmployeeRequest.fieldCode => input.code.trim().isEmpty,
    _ => false,
  };

  static String? _blankToNull(String value) => value.trim().isEmpty ? null : value.trim();

  /// A translation key when [value] is blank (if [required]) or longer than
  /// [maxLength] characters as MySQL counts them.
  static String? _check(String value, int maxLength, {bool required = true}) {
    final trimmed = value.trim();
    if (required && trimmed.isEmpty) return AdminTextKeys.employeeFieldErrorRequired;
    if (trimmed.runes.length > maxLength) return AdminTextKeys.employeeFieldErrorTooLong;
    return null;
  }

  /// The phone rule shared with the server ([PhoneNumbers]): optional, but
  /// when given, an international number with `+` and its country code.
  static String? _checkPhone(String value) {
    if (value.trim().isEmpty) return null;
    return switch (PhoneNumbers.check(value).problem) {
      null => null,
      PhoneNumberProblem.notANumber => AdminTextKeys.employeeFieldErrorPhoneLetters,
      PhoneNumberProblem.missingCountryCode => AdminTextKeys.employeeFieldErrorPhoneCountryCode,
      PhoneNumberProblem.invalid => AdminTextKeys.employeeFieldErrorPhoneInvalid,
    };
  }

  static String? _checkEmail(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return null;
    if (trimmed.runes.length > CreateEmployeeRequest.maxEmailLength) return AdminTextKeys.employeeFieldErrorTooLong;
    return _emailShape.hasMatch(trimmed) ? null : AdminTextKeys.employeeFieldErrorEmail;
  }

  void _change(VoidCallback update) {
    update();
    _fieldErrors = const {};
    _formFailure = null;
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
