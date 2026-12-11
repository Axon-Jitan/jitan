import 'package:admin_web/src/employees/add_employee_controller.dart';
import 'package:admin_web/src/l10n/admin_text_keys.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jitan_api_client/jitan_api_client.dart';
import 'package:jitan_models/jitan_models.dart';

import '../support/fake_companies_api.dart';
import '../support/fake_employees_api.dart';
import '../support/fake_schedules_api.dart';

NewEmployeeInput _input({String first = 'Disan', String code = 'SBW', String email = ''}) =>
    (firstName: first, lastName: 'Ssebowa', code: code, phone: '', email: email);

ApiClientException _server(int status, String code, {String? field}) =>
    ApiClientException.server(status, ApiError(code: code, message: 'x', field: field));

final _white = groupSchedule(
  3,
  'White collar',
  work: workDays([1, 2, 3, 4, 5], '08:00', '16:30'),
  breakDays: breaks([1, 2, 3, 4, 5], '12:00', 30),
);
final _drivers = groupSchedule(
  4,
  'Drivers',
  work: workDays([1, 2, 3, 4, 5], '06:00', '14:30'),
  breakDays: breaks([1, 2, 3, 4, 5], '10:00', 30),
);
final _night = groupSchedule(5, 'Night', status: GroupScheduleStatus.noSchedule);

void main() {
  late FakeEmployeesApi employees;
  late FakeGroupsApi groups;
  late FakeCompaniesApi companies;
  late FakeSchedulesApi schedules;
  late AddEmployeeController controller;

  setUp(() {
    employees = FakeEmployeesApi();
    groups = FakeGroupsApi();
    companies = FakeCompaniesApi();
    schedules = FakeSchedulesApi();
    controller = AddEmployeeController(
      employeesApi: employees,
      groupsApi: groups,
      companiesApi: companies,
      schedulesApi: schedules,
    );
  });
  tearDown(() => controller.dispose());

  /// The Work choices loaded, as when the panel opens.
  Future<void> loaded() async {
    final loading = controller.loadOptions();
    await Future<void>.delayed(Duration.zero);
    companies.succeed([company(7, 'Almeco'), company(8, 'PCA')]);
    await Future<void>.delayed(Duration.zero);
    groups.succeed(const [
      GroupSummary(id: 3, name: 'White collar'),
      GroupSummary(id: 4, name: 'Drivers'),
      GroupSummary(id: 5, name: 'Night'),
    ]);
    await Future<void>.delayed(Duration.zero);
    schedules.succeedList([_white, _drivers, _night]);
    await loading;
  }

  test('Add employee checks the required fields and the email before sending anything', () async {
    await loaded();
    await controller.create(_input(first: ' ', email: 'disan.example.com'));

    expect(controller.created, isNull);
    expect(controller.fieldErrors, {
      CreateEmployeeRequest.fieldFirstName: AdminTextKeys.employeeFieldErrorRequired,
      CreateEmployeeRequest.fieldEmail: AdminTextKeys.employeeFieldErrorEmail,
    });
    expect(employees.creates, isEmpty, reason: 'nothing is sent with a problem on the page');
  });

  test('nothing is sent before the Work choices are loaded', () async {
    await controller.create(_input());
    expect(employees.creates, isEmpty);
  });

  test('Work: no company is chosen for HR; Work schedule offers only the chosen groups\' hours', () async {
    await loaded();
    expect(controller.companyIds, isEmpty, reason: 'the Employees filter never chooses');

    controller.setCompanies([8]);
    expect(controller.companyIds, [8]);

    controller.setGroups([3]);
    expect([for (final s in controller.scheduleChoices) s.group.name], ['White collar']);
    expect(controller.scheduleGroupId, 3, reason: 'one choice: chosen for HR');

    controller.setGroups([3, 4, 5]);
    expect(
      [for (final s in controller.scheduleChoices) s.group.name],
      ['White collar', 'Drivers'],
      reason: 'Night has no hours',
    );
    expect(controller.scheduleGroupId, isNull, reason: 'several: HR chooses');
    controller.setScheduleGroup(4);
    expect(controller.scheduleGroupId, 4);
  });

  test('creating sends everything in one request, then asks for the onboarding QR', () async {
    await loaded();
    controller
      ..setCompanies([7, 8])
      ..setGroups([3, 4])
      ..setScheduleGroup(4);

    final creating = controller.create(_input());
    expect(controller.submitting, isTrue);
    final (companyId, request) = employees.creates.single;
    expect(companyId, 7);
    expect(request.companyIds, [7, 8]);
    expect(request.groupIds, [3, 4]);
    expect(request.scheduleGroupId, 4);
    expect(request.email, isNull, reason: 'blank email is not sent');

    employees.createSucceeds(employee(20, 'Disan', 'Ssebowa', 'SBW'));
    await Future<void>.delayed(Duration.zero);
    await creating;
    expect(controller.created?.id, 20);
    expect(controller.createdIn, 7, reason: 'set up asks the QR through the first company');
  });

  test('a taken code is marked under the code', () async {
    await loaded();
    controller.setCompanies([7]);
    final creating = controller.create(_input());
    employees.createFails(_server(409, ApiErrorCode.duplicateEmployeeCode, field: 'code'));
    await creating;

    expect(controller.created, isNull);
    expect(controller.fieldErrors, {CreateEmployeeRequest.fieldCode: AdminTextKeys.employeeFieldErrorDuplicateCode});
  });

  test('a group no longer available is marked under the groups', () async {
    await loaded();
    controller
      ..setCompanies([7])
      ..setGroups([3]);
    final creating = controller.create(_input());
    employees.createFails(_server(400, ApiErrorCode.validationFailed, field: CreateEmployeeRequest.fieldGroupIds));
    await creating;

    expect(controller.created, isNull);
    expect(controller.fieldErrors, {CreateEmployeeRequest.fieldGroupIds: AdminTextKeys.employeeFieldErrorUnavailable});
  });

  test('save without a company preserves details and groups and defers company-scoped onboarding', () async {
    await loaded();
    controller.setGroups([3]);
    final creating = controller.create(_input());
    final (through, request) = employees.creates.single;
    expect(through, isNull);
    expect(request.companyIds, isEmpty);
    expect(request.groupIds, [3]);
    expect(request.code, isNotEmpty);
    employees.createSucceeds(employee(21, 'Disan', 'Ssebowa', 'SBW'));
    await creating;
    expect(controller.createdIn, isNull);
    expect(controller.created?.id, 21);
  });

  test('a selected company is used for creation and onboarding', () async {
    await loaded();

    controller.setCompanies([8, 7]);
    final creating = controller.create(_input());
    final (through, request) = employees.creates.single;
    expect(through, 8);
    expect(request.companyIds, [8, 7]);
    employees.createSucceeds(employee(21, 'Disan', 'Ssebowa', 'SBW'));
    await creating;
    expect(controller.createdIn, 8, reason: 'set up asks the QR there');
  });
}
