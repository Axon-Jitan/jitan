import 'dart:convert';

import 'package:jitan_models/jitan_models.dart';
import 'package:test/test.dart';

import '../support/test_app.dart';

/// Birthdays on the proposed `tblUser` columns (GAP-17), with an in-memory
/// store. The SQL is in `integration/birthday_integration_test.dart`.
void main() {
  TestApp app({bool birthdaysOn = true}) {
    final app = TestApp(devUserId: 9, activeUserIds: {9}, birthdaysOn: birthdaysOn);
    app.companies.existingIds = {7};
    return app;
  }

  String body(Object? birthday) =>
      jsonEncode({'firstName': 'Hanne', 'lastName': 'Peeters', 'code': 'HPE', 'birthday': birthday});

  test('Add employee keeps the birthday with the employee, in the same transaction', () async {
    final a = app();

    final response = await a.post('/companies/7/employees', body({'day': 14, 'month': 3}));

    expect(response.statusCode, 201);
    expect(a.birthdays.birthdays, {100: Birthday.of(14, 3)});
    expect(a.transactions.outcomes, ['commit']);
  });

  test('29 February is a birthday; 30 February and month 13 are refused, nothing written', () async {
    final a = app();
    expect((await a.post('/companies/7/employees', body({'day': 30, 'month': 2}))).statusCode, 400);
    expect((await a.post('/companies/7/employees', body({'day': 1, 'month': 13}))).statusCode, 400);
    expect(a.employees.writes, isEmpty);

    expect((await a.post('/companies/7/employees', body({'day': 29, 'month': 2}))).statusCode, 201);
    expect(a.birthdays.birthdays.values, [Birthday.of(29, 2)]);
  });

  test('a server without birthdays refuses one on the birthday field and says it has none', () async {
    final a = app(birthdaysOn: false);

    final response = await a.post('/companies/7/employees', body({'day': 14, 'month': 3}));

    expect(response.statusCode, 400);
    expect(((await jsonBody(response))['error']! as Map)['field'], 'birthday');
    expect(a.employees.writes, isEmpty);
    expect(await jsonBody(await a.get('/features')), {'visitors': false, 'birthdays': false});
    expect(await jsonBody(await app().get('/features')), {'visitors': false, 'birthdays': true});
  });

  test('the employee\'s details carry their birthday; none when not entered', () async {
    final a = app();
    a.employees.details = {
      (7, 1): const EmployeeDetails(
        id: 1,
        companyId: 7,
        companyName: 'Almeco',
        firstName: 'Hanne',
        lastName: 'Peeters',
        code: 'HPE',
        groups: [],
        phone: null,
        isActive: true,
        isActivated: true,
      ),
    };
    expect(EmployeeDetails.fromJson(await jsonBody(await a.get('/companies/7/employees/1'))).birthday, isNull);

    a.birthdays.birthdays[1] = Birthday.of(14, 3)!;
    expect(EmployeeDetails.fromJson(await jsonBody(await a.get('/companies/7/employees/1'))).birthday, Birthday.of(14, 3));
  });

  test('GET /me carries the person\'s own birthday, never anyone else\'s', () async {
    final a = app();
    a.onboarding.users = {9: (userId: 9, firstName: 'Disan', lastName: 'Ssebowa', code: 'SBW', isActive: true)};
    a.birthdays.birthdays[10] = Birthday.of(1, 1)!;
    expect(EmployeeAccount.fromJson(await jsonBody(await a.get('/me'))).birthday, isNull);

    a.birthdays.birthdays[9] = Birthday.of(17, 12)!;
    expect(EmployeeAccount.fromJson(await jsonBody(await a.get('/me'))).birthday, Birthday.of(17, 12));
  });
}
