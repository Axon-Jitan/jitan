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

  test('editing in the middle keeps the cursor where HR is, not at the end', () {
    const formatter = PhoneNumberInputFormatter();
    TextEditingValue edit(String before, String after, int cursor) => formatter.formatEditUpdate(
      TextEditingValue(text: before),
      TextEditingValue(text: after, selection: TextSelection.collapsed(offset: cursor)),
    );

    String digitsBeforeCursor(TextEditingValue v) => v.text.substring(0, v.selection.baseOffset).replaceAll(' ', '');

    // A digit typed after "+32 47" (one too many, so not grouped): the cursor stays after it.
    var result = edit('+32 470 12 34 56', '+32 4790 12 34 56', 7);
    expect(result.text.replaceAll(' ', ''), '+324790123456');
    expect(digitsBeforeCursor(result), '+32479');

    // A digit deleted in the middle: the cursor stays there.
    result = edit('+32 470 12 34 56', '+32 470 2 34 56', 8);
    expect(result.text, '+32 470 23 45 6');
    expect(digitsBeforeCursor(result), '+32470');

    // Deleting a space deletes the digit before it, and the cursor is there.
    result = edit('+32 470 12 34 56', '+32 47012 34 56', 7);
    expect(result.text, '+32 471 23 45 6');
    expect(digitsBeforeCursor(result), '+3247');

    // Typing at the end still ends at the end.
    result = edit('+32 470 12 34 5', '+32 470 12 34 56', 16);
    expect(result.selection.baseOffset, result.text.length);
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
