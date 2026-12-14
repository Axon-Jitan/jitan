import 'package:admin_web/src/companies/companies_controller.dart';
import 'package:admin_web/src/companies/companies_screen.dart';
import 'package:admin_web/src/companies/company_dialog.dart';
import 'package:admin_web/src/employees/add_employee_dialog.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jitan_api_client/jitan_api_client.dart';
import 'package:jitan_core/jitan_core.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../support/fake_assignments_api.dart';
import '../support/fake_companies_api.dart';
import '../support/fake_employees_api.dart';
import '../support/fake_schedules_api.dart';

final _now = DateTime(2026, 10, 7, 14);

/// The employees an opened company asks for.
late FakeEmployeesApi employees;

/// What taking an employee out of a company asks and does.
late FakeEmployeeAssignmentsApi assignments;

Future<FakeCompaniesApi> _pumpScreen(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1440, 1024);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final api = FakeCompaniesApi();
  employees = FakeEmployeesApi();
  assignments = FakeEmployeeAssignmentsApi();
  await tester.pumpWidget(
    TranslationScope(
      translations: Translations.english(),
      child: MaterialApp(
        theme: JitanTheme.light(),
        home: Scaffold(
          body: CompaniesScreen(
            api: api,
            employeesApi: employees,
            assignmentsApi: assignments,
            groupsApi: FakeGroupsApi(),
            schedulesApi: FakeSchedulesApi(),
            clock: () => _now,
          ),
        ),
      ),
    ),
  );
  return api;
}

void main() {
  testWidgets('shows the header and a loading state first', (tester) async {
    await _pumpScreen(tester);

    expect(find.text('Companies'), findsOneWidget);
    expect(find.text('View and manage companies in Jitan.'), findsOneWidget);
    expect(find.text('Search companies'), findsNothing);
    expect(find.text('Loading companies…'), findsOneWidget);
  });

  testWidgets('renders every column from the API data', (tester) async {
    final api = await _pumpScreen(tester);

    api.succeed([
      company(1, 'Almeco', employees: 48, lastUpdatedAt: DateTime(2026, 10, 7, 9)),
      company(2, 'PCA', employees: 36, lastUpdatedAt: DateTime(2026, 10, 6, 23, 50)),
      company(3, 'Akwa Plus', employees: 21, lastUpdatedAt: DateTime(2026, 10, 4)),
      company(4, 'Proceq', active: false, employees: 19),
    ]);
    await tester.pump();

    for (final header in ['Company', 'Employees', 'Last updated']) {
      expect(find.text(header), findsOneWidget, reason: header);
    }
    expect(find.text('Status'), findsNothing, reason: 'only the exception is marked, beside the name');
    expect(find.text('Locations'), findsNothing, reason: 'a company has no places of its own');
    // The counts stand on the filter: All 4, Active 3, Inactive 1; no line under the title.
    final pills = find.byType(JitanTextTabs<CompanyStatusFilter>);
    for (final count in ['4', '3', '1']) {
      expect(
        find.descendant(of: pills, matching: find.text(count)),
        findsOneWidget,
        reason: count,
      );
    }
    expect(find.text('View and manage companies in Jitan.'), findsNothing);
    // One line of controls, all one height, Add at its right end.
    final search = tester.getRect(find.byType(JitanSearchField));
    final add = tester.getRect(find.widgetWithText(JitanPrimaryButton, 'Add company'));
    expect([search.height, tester.getRect(pills).height, add.height], everyElement(40));
    expect(add.center.dy, search.center.dy);
    expect(tester.getRect(pills).right, lessThan(search.left), reason: 'what is shown at the left');
    expect(add.left, greaterThan(search.right), reason: 'what can be done at the right');
    expect(find.text('Almeco'), findsOneWidget);
    expect(find.text('48 employees'), findsOneWidget);
    expect(find.text('Today'), findsOneWidget);
    expect(find.text('Yesterday'), findsOneWidget);
    expect(find.text('3 days ago'), findsOneWidget);
    expect(find.text('Active'), findsOneWidget, reason: 'only the pill: an active company is not labelled');
    expect(find.text('Inactive'), findsNWidgets(2), reason: 'Proceq’s tag and the pill');
    expect(find.byType(JitanInitials), findsNWidgets(4));
    expect(find.text('AL'), findsOneWidget, reason: 'one word: its first two letters');
    expect(find.text('AP'), findsOneWidget, reason: 'Akwa Plus');
    expect(
      tester.getRect(find.text('Last updated')).right,
      tester.getRect(find.text('Today')).right,
      reason: 'the heading ends where its values end',
    );
    expect(tester.getRect(find.text('48 employees')).left, tester.getRect(find.text('Employees')).left);
    // Proceq has no event-log history: its "Last updated" is a placeholder.
    expect(find.text('—'), findsOneWidget);
  });

  testWidgets('shows the empty state when there are no companies', (tester) async {
    final api = await _pumpScreen(tester);

    api.succeed(<CompanySummary>[]);
    await tester.pump();

    expect(find.text('No companies yet'), findsOneWidget);
    expect(find.text('Company'), findsNothing, reason: 'no empty table');
  });

  testWidgets('searching shows a no-match state naming the search', (tester) async {
    final api = await _pumpScreen(tester);
    api.succeed([company(1, 'Almeco')]);
    await tester.pump();

    await tester.enterText(find.byType(TextField), 'Zeta');
    await tester.pump(const Duration(milliseconds: 350));
    expect(api.calls.last, 'Zeta');

    api.succeed(<CompanySummary>[]);
    await tester.pump();

    expect(find.text('No matching companies'), findsOneWidget);
    expect(find.text('No company name contains “Zeta”.'), findsOneWidget);
  });

  testWidgets('a failure shows an error with retry, and retry reloads', (tester) async {
    final api = await _pumpScreen(tester);

    api.fail(serverError(503, ApiErrorCode.databaseUnavailable));
    await tester.pump();

    expect(find.text('Jitan is temporarily unavailable · Try again →'), findsOneWidget);
    expect(find.text('server detail'), findsNothing, reason: 'server diagnostics are not shown');

    await tester.tap(find.text('Jitan is temporarily unavailable · Try again →'));
    await tester.pump();
    expect(api.calls, hasLength(2));

    api.succeed([company(1, 'Almeco')]);
    await tester.pump();
    await tester.pump();
    expect(find.text('Almeco'), findsOneWidget);
  });

  testWidgets('maps each failure kind to its own message', (tester) async {
    final cases = <ApiClientException, String>{
      const ApiClientException.network('offline'): 'Can’t reach Jitan',
      serverError(401, ApiErrorCode.unauthenticated): 'You’re not signed in',
      serverError(403, ApiErrorCode.forbidden): 'No access',
      serverError(500, ApiErrorCode.internalError): 'Something went wrong',
      const ApiClientException.invalidResponse(502, 'html'): 'Something went wrong',
    };
    for (final MapEntry(key: failure, value: title) in cases.entries) {
      final api = await _pumpScreen(tester);
      api.fail(failure);
      await tester.pump();
      expect(find.text('$title · Try again →'), findsOneWidget, reason: '$failure');
      await tester.pumpWidget(const SizedBox());
    }
  });

  group('Figma 1524', () {
    final almeco = company(1, 'Almeco', employees: 15, lastUpdatedAt: DateTime(2026, 10, 7, 9, 42));
    final pca = company(2, 'PCA', employees: 8);
    final proceq = company(3, 'Proceq', active: false);

    testWidgets('the tabs narrow the list to active or inactive companies', (tester) async {
      final api = await _pumpScreen(tester);
      api.succeed([almeco, pca, proceq]);
      await tester.pump();

      await tester.tap(find.text('Inactive').first);
      await tester.pump();
      expect(find.text('Proceq'), findsOneWidget);
      expect(find.text('Almeco'), findsNothing);
    });

    testWidgets('Add company: ready to type; a name already in Jitan is said at once; the new one lights up', (
      tester,
    ) async {
      final api = await _pumpScreen(tester);
      api.succeed([almeco, pca]);
      await tester.pump();

      await tester.tap(find.widgetWithText(JitanPrimaryButton, 'Add company'));
      await tester.pumpAndSettle();
      expect(find.text('As people know it, e.g. Almeco.'), findsOneWidget);

      await tester.enterText(find.byType(TextField).last, 'almecó');
      await tester.pump();
      expect(find.text('Almeco is already in Jitan.'), findsOneWidget);
      expect(
        tester.widget<JitanPrimaryButton>(find.widgetWithText(JitanPrimaryButton, 'Add company').last).onPressed,
        isNull,
      );

      await tester.enterText(find.byType(TextField).last, 'Proceq');
      await tester.pump();
      await tester.tap(find.widgetWithText(JitanPrimaryButton, 'Add company').last);
      await tester.pumpAndSettle();

      expect(api.writes, ['create Proceq']);
      expect(find.text('Proceq'), findsOneWidget);
      expect(find.text('Proceq added'), findsOneWidget);
      expect(find.text('Add location'), findsOneWidget);
      await tester.pump(const Duration(seconds: 4));
    });

    testWidgets('a name the server finds taken is said under the field', (tester) async {
      final api = await _pumpScreen(tester);
      api.succeed([almeco]);
      await tester.pump();
      api.writeFailure = serverError(409, 'duplicate_company_name');

      await tester.tap(find.widgetWithText(JitanPrimaryButton, 'Add company'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, 'Societe');
      await tester.pump();
      await tester.tap(find.widgetWithText(JitanPrimaryButton, 'Add company').last);
      await tester.pumpAndSettle();

      expect(find.text('Societe is already in Jitan.'), findsOneWidget);
    });

    testWidgets('a row opens the company: Save waits for a change; rename is saved', (tester) async {
      final api = await _pumpScreen(tester);
      api.succeed([almeco, pca]);
      await tester.pump();
      api.answer = (_) => company(1, 'Almeco Group', employees: 15);

      await tester.tap(find.text('Almeco'));
      await tester.pumpAndSettle();
      expect(find.text('Active · 15 employees'), findsOneWidget);
      expect(find.text('15'), findsOneWidget, reason: 'beside the Employees heading');
      expect(tester.widget<JitanPrimaryButton>(find.widgetWithText(JitanPrimaryButton, 'Save')).onPressed, isNull);

      await tester.enterText(find.byType(TextField).last, 'Almeco Group');
      await tester.pump();
      await tester.tap(find.widgetWithText(JitanPrimaryButton, 'Save'));
      await tester.pumpAndSettle();

      expect(api.writes, ['rename 1 Almeco Group']);
      expect(find.text('Almeco Group'), findsOneWidget);
    });

    testWidgets('an opened company shows its first five employees, and how many more', (tester) async {
      final api = await _pumpScreen(tester);
      api.succeed([almeco, pca]);
      await tester.pump();

      await tester.tap(find.text('Almeco'));
      await tester.pumpAndSettle();
      expect(employees.calls, [(1, null)]);
      expect(find.text('Loading employees…'), findsOneWidget);

      employees.succeed([
        employee(1, 'Jonas', 'Claes', 'JCL'),
        employee(2, 'Sofie', 'Claeys', 'SCL'),
        employee(3, 'Emma', 'De Smet', 'EDS'),
        employee(4, 'Kevin', 'De Vos', 'KDV'),
        employee(5, 'Elke', 'Desmet', 'EDE'),
        employee(6, 'Tom', 'Dubois', 'TDU'),
        employee(7, null, null, 'XYZ'),
      ]);
      await tester.pumpAndSettle();

      expect(find.text('Loading employees…'), findsNothing);
      expect(find.text('Jonas Claes'), findsOneWidget);
      expect(find.text('JCL'), findsOneWidget);
      expect(find.text('Elke Desmet'), findsOneWidget);
      expect(find.text('Tom Dubois'), findsNothing, reason: 'five are shown');
      expect(find.text('View all 15 employees'), findsOneWidget, reason: 'one way to all of them');
      expect(find.text('Last changed Wednesday 7 October, 09:42'), findsOneWidget);
      expect(find.text('It can no longer be chosen. Nothing is deleted.'), findsOneWidget);
    });

    testWidgets('Take out shows under the pointer, asks first, and the company shows what is left', (tester) async {
      final api = await _pumpScreen(tester);
      api.succeed([almeco, pca]);
      await tester.pump();
      await tester.tap(find.text('Almeco'));
      await tester.pumpAndSettle();
      employees.succeed([employee(1, 'Jonas', 'Claes', 'JCL'), employee(2, 'Sofie', 'Claeys', 'SCL')]);
      await tester.pumpAndSettle();
      expect(find.text('Take out'), findsNothing);

      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      addTearDown(mouse.removePointer);
      await mouse.moveTo(tester.getCenter(find.text('Sofie Claeys')));
      await tester.pump();
      expect(find.text('SCL'), findsNothing, reason: 'the code gives way');
      expect(find.text('JCL'), findsOneWidget);

      // Sofie also works for PCA: she is taken out of Almeco through PCA.
      assignments.byKind[AssignmentKind.companies] = [
        const AssignmentOption(id: 1, name: 'Almeco', isActive: true, isAssigned: true),
        const AssignmentOption(id: 2, name: 'PCA', isActive: true, isAssigned: true),
      ];
      await tester.tap(find.text('Take out'));
      await tester.pumpAndSettle();
      expect(find.text('Take Sofie out of Almeco?'), findsOneWidget);
      await tester.tap(find.widgetWithText(JitanPrimaryButton, 'Take out'));
      await tester.pumpAndSettle();

      expect(assignments.removes, [(2, 2, AssignmentKind.companies, 1)]);
      expect(find.text('Sofie Claeys'), findsNothing);
      employees.succeed([employee(1, 'Jonas', 'Claes', 'JCL')]);
      api.succeed([company(1, 'Almeco', employees: 14), pca]);
      await tester.pumpAndSettle();
      expect(find.text('Active · 14 employees'), findsOneWidget);
      expect(find.text('View all 14 employees'), findsOneWidget);
    });

    testWidgets('someone who works only for this company is not taken out, and is told why', (tester) async {
      final api = await _pumpScreen(tester);
      api.succeed([almeco, pca]);
      await tester.pump();
      await tester.tap(find.text('Almeco'));
      await tester.pumpAndSettle();
      employees.succeed([employee(1, 'Jonas', 'Claes', 'JCL')]);
      await tester.pumpAndSettle();

      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      addTearDown(mouse.removePointer);
      await mouse.moveTo(tester.getCenter(find.text('Jonas Claes')));
      await tester.pump();
      assignments.byKind[AssignmentKind.companies] = [
        const AssignmentOption(id: 1, name: 'Almeco', isActive: true, isAssigned: true),
        const AssignmentOption(id: 2, name: 'PCA', isActive: true, isAssigned: false),
      ];
      await tester.tap(find.text('Take out'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(JitanPrimaryButton, 'Take out'));
      await tester.pumpAndSettle();

      expect(assignments.removes, isEmpty);
      expect(
        find.text('Jonas works only for Almeco. Add them to another company first, or deactivate them.'),
        findsOneWidget,
      );
      expect(tester.widget<JitanPrimaryButton>(find.widgetWithText(JitanPrimaryButton, 'Take out')).onPressed, isNull);
    });

    testWidgets('Add employee opens Add employee with the company chosen; not for an inactive company', (tester) async {
      final api = await _pumpScreen(tester);
      api.succeed([almeco, proceq]);
      await tester.pump();
      await tester.tap(find.text('Proceq'));
      await tester.pumpAndSettle();
      expect(find.text('Add employee'), findsNothing, reason: 'Proceq is inactive');
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Almeco'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add employee'));
      await tester.pumpAndSettle();
      expect(find.byType(AddEmployeeDialog), findsOneWidget);
      expect(find.byType(CompanyDialog), findsNothing);
    });

    testWidgets('employees that can’t be loaded: one line, and a click tries again', (tester) async {
      final api = await _pumpScreen(tester);
      api.succeed([almeco, pca]);
      await tester.pump();
      await tester.tap(find.text('Almeco'));
      await tester.pumpAndSettle();

      employees.fail(const ApiClientException.network('offline'));
      await tester.pumpAndSettle();
      expect(find.text('The employees could not be loaded. Try again →'), findsOneWidget);

      await tester.tap(find.text('The employees could not be loaded. Try again →'));
      await tester.pumpAndSettle();
      expect(employees.calls, hasLength(2));
      employees.succeed([employee(1, 'Jonas', 'Claes', 'JCL')]);
      await tester.pumpAndSettle();
      expect(find.text('Jonas Claes'), findsOneWidget);
    });

    testWidgets('an inactive company without employees: that first with Reactivate, and no Employees section', (
      tester,
    ) async {
      final api = await _pumpScreen(tester);
      api.succeed([almeco, proceq]);
      await tester.pump();

      expect(find.text('No employees yet'), findsOneWidget, reason: 'Proceq’s row');
      await tester.tap(find.text('Proceq'));
      await tester.pumpAndSettle();

      expect(employees.calls, isEmpty);
      expect(find.text('This company is inactive'), findsOneWidget);
      expect(find.text('It can’t be chosen until you reactivate it.'), findsOneWidget);
      expect(find.text('Employees'), findsOneWidget, reason: 'only the column heading of the list behind');
      expect(find.textContaining('View all'), findsNothing);
      expect(
        tester.getTopLeft(find.text('This company is inactive')).dy,
        lessThan(tester.getTopLeft(find.text('Company name')).dy),
        reason: 'before the name',
      );

      api.answer = (_) => company(3, 'Proceq');
      await tester.tap(find.text('Reactivate'));
      await tester.pumpAndSettle();
      expect(api.writes, ['reactivate 3']);
      expect(find.text('Proceq reactivated'), findsOneWidget);
    });

    testWidgets('an active company without employees says so once, and offers Add employee', (tester) async {
      final api = await _pumpScreen(tester);
      api.succeed([almeco, company(4, 'Nieuw')]);
      await tester.pump();
      await tester.tap(find.text('Nieuw'));
      await tester.pumpAndSettle();

      expect(employees.calls, isEmpty);
      expect(find.text('No employees yet'), findsNWidgets(2), reason: 'the row behind, and once in the panel');
      expect(find.text('Add employee'), findsOneWidget);
      expect(find.text('Deactivate company'), findsOneWidget);
    });

    testWidgets('Deactivate is saved at once, and the company greys', (tester) async {
      final api = await _pumpScreen(tester);
      api.succeed([almeco, pca]);
      await tester.pump();
      api.answer = (_) => company(2, 'PCA', active: false, employees: 8);

      await tester.tap(find.text('PCA'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Deactivate'));
      await tester.pumpAndSettle();

      expect(api.writes, ['deactivate 2']);
      expect(find.text('PCA deactivated'), findsOneWidget);
    });

    testWidgets('a later message replaces "added", whose Add location does not keep it on screen', (tester) async {
      final api = await _pumpScreen(tester);
      api.succeed([almeco, pca]);
      await tester.pump();

      await tester.tap(find.widgetWithText(JitanPrimaryButton, 'Add company'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, 'Proceq');
      await tester.pump();
      await tester.tap(find.widgetWithText(JitanPrimaryButton, 'Add company').last);
      await tester.pumpAndSettle();
      expect(find.text('Proceq added'), findsOneWidget);

      api.answer = (_) => company(2, 'PCA', active: false, employees: 8);
      await tester.tap(find.text('PCA'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Deactivate'));
      await tester.pumpAndSettle();

      expect(find.text('PCA deactivated'), findsOneWidget);
      expect(find.text('Proceq added'), findsNothing);
      await tester.pump(const Duration(seconds: 10));
      await tester.pumpAndSettle();
      expect(find.text('PCA deactivated'), findsNothing, reason: 'messages fade');
    });

    testWidgets('while searching, a name outside the search is still said to be taken', (tester) async {
      final api = await _pumpScreen(tester);
      api.succeed([almeco, pca]);
      await tester.pump();

      await tester.enterText(find.byType(TextField).first, 'PC');
      await tester.pump(const Duration(milliseconds: 400));
      api.succeed([pca]);
      await tester.pump();

      await tester.tap(find.text('PCA'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, 'Almeco');
      await tester.pump();

      expect(find.text('Almeco is already in Jitan.'), findsOneWidget);
      expect(tester.widget<JitanPrimaryButton>(find.widgetWithText(JitanPrimaryButton, 'Save')).onPressed, isNull);
    });

    testWidgets('the very first time: no card, one line and the button', (tester) async {
      final api = await _pumpScreen(tester);
      api.succeed(<CompanySummary>[]);
      await tester.pump();

      expect(find.text('No companies yet'), findsOneWidget);
      expect(find.text('Add the first one to start. Its employees, workplace and schedules follow.'), findsOneWidget);
      expect(
        find.widgetWithText(JitanPrimaryButton, 'Add company'),
        findsOneWidget,
        reason: 'only the one with the text',
      );
      expect(find.text('Search companies'), findsNothing);
    });
  });
}
