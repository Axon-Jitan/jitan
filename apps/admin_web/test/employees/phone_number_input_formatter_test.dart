import 'package:admin_web/src/employees/add_employee_controller.dart';
import 'package:admin_web/src/employees/phone_number_input_formatter.dart';
import 'package:admin_web/src/l10n/admin_text_keys.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jitan_models/jitan_models.dart';

import '../support/fake_companies_api.dart';
import '../support/fake_employees_api.dart';
import '../support/fake_schedules_api.dart';

void main() {
  testWidgets('the phone field keeps only + and digits and arranges them as typed', (tester) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TextField(controller: controller, inputFormatters: const [PhoneNumberInputFormatter()]),
        ),
      ),
    );

    await tester.enterText(find.byType(TextField), '+32470123456');
    expect(controller.text, '+32 470 12 34 56');

    await tester.enterText(find.byType(TextField), 'cbc');
    expect(controller.text, '', reason: 'letters are not typed');

    await tester.enterText(find.byType(TextField), '+32 47a0');
    expect(controller.text, startsWith('+32 470'));
  });

  test('Add employee refuses a phone without country code; a good one is sent in Jitan\'s form', () async {
    final employees = FakeEmployeesApi();
    final companies = FakeCompaniesApi();
    final groups = FakeGroupsApi();
    final schedules = FakeSchedulesApi();
    final controller = AddEmployeeController(
      employeesApi: employees,
      groupsApi: groups,
      companiesApi: companies,
      schedulesApi: schedules,
    );
    addTearDown(controller.dispose);
    NewEmployeeInput input(String phone) => (firstName: 'A', lastName: 'B', code: 'C', phone: phone, email: '');
    final loading = controller.loadOptions();
    await Future<void>.delayed(Duration.zero);
    companies.succeed(const []);
    await Future<void>.delayed(Duration.zero);
    groups.succeed(const []);
    await Future<void>.delayed(Duration.zero);
    schedules.succeedList(const []);
    await loading;

    await controller.create(input('0470 12 34 56'));
    expect(controller.fieldErrors, {
      CreateEmployeeRequest.fieldPhone: AdminTextKeys.employeeFieldErrorPhoneCountryCode,
    });
    await controller.create(input('+3247'));
    expect(controller.fieldErrors, {CreateEmployeeRequest.fieldPhone: AdminTextKeys.employeeFieldErrorPhoneInvalid});
    await controller.create(input('+32abc'));
    expect(controller.fieldErrors, {CreateEmployeeRequest.fieldPhone: AdminTextKeys.employeeFieldErrorPhoneLetters});

    final creating = controller.create(input('+32470123456'));
    expect(controller.fieldErrors, isEmpty);
    expect(employees.creates.single.$2.phone, '+32 470 12 34 56');
    employees.createSucceeds(employee(1, 'A', 'B', 'C'));
    await creating;
  });
}
