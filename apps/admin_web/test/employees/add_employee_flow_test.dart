import 'package:admin_web/src/company_context/current_company.dart';
import 'package:admin_web/src/employees/employees_screen.dart';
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

/// Add employee from the Employees page, one page (Figma `1634:435`):
/// details, companies, groups and the hours together → the onboarding QR
/// (`1634:654`) → Done, and the list reloads.
void main() {
  late FakeEmployeesApi employees;
  late FakeGroupsApi groups;
  late FakeCompaniesApi companies;
  late FakeSchedulesApi schedules;

  Future<void> pumpPage(WidgetTester tester, {bool birthdays = false}) async {
    tester.view.physicalSize = const Size(1440, 1024);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    employees = FakeEmployeesApi();
    groups = FakeGroupsApi();
    companies = FakeCompaniesApi();
    schedules = FakeSchedulesApi();
    final current = CurrentCompanyController()..select(company(7, 'Almeco'));
    addTearDown(current.dispose);

    await tester.pumpWidget(
      TranslationScope(
        translations: Translations.english(),
        child: CurrentCompanyScope(
          controller: current,
          child: MaterialApp(
            theme: JitanTheme.web(),
            home: Scaffold(
              body: EmployeesScreen(
                api: employees,
                groupsApi: groups,
                companiesApi: companies,
                schedulesApi: schedules,
                assignmentsApi: FakeEmployeeAssignmentsApi(),
                birthdays: () => birthdays,
              ),
            ),
          ),
        ),
      ),
    );
    employees.succeed([employee(1, 'Disan', 'Ssebowa', 'SBW')]);
    await tester.pump();
  }

  /// The text box of the field labelled [label].
  Finder field(String label) => find.descendant(
    of: find.byWidgetPredicate((widget) => widget is JitanTextField && widget.label == label),
    matching: find.byType(TextField),
  );

  Future<void> openAdd(WidgetTester tester) async {
    await tester.tap(find.widgetWithText(JitanPrimaryButton, 'Add employee'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  }

  Future<void> fillDetails(WidgetTester tester, {String code = 'KDV'}) async {
    await openAdd(tester);
    await tester.enterText(field('First name'), 'Kevin');
    await tester.enterText(field('Last name'), 'De Vos');
    await tester.enterText(field('Employee code'), code);
  }

  /// The Work choices, asked for when the panel opens, arrive.
  Future<void> loadWork(WidgetTester tester, {List<CompanySummary>? all}) async {
    companies.succeed(all ?? [company(7, 'Almeco'), company(8, 'PCA')]);
    await tester.pump();
    groups.succeed(const [GroupSummary(id: 3, name: 'White collar'), GroupSummary(id: 4, name: 'Drivers')]);
    await tester.pump();
    schedules.succeedList([_white, _drivers]);
    await tester.pump();
  }

  Future<void> choose(WidgetTester tester, String fieldLabel, List<String> options) async {
    // Picking closes the list, so it is opened again for each option.
    for (final option in options) {
      await tester.tap(
        find
            .descendant(of: find.widgetWithText(JitanMultiSelectField<int>, fieldLabel), matching: find.byType(InkWell))
            .first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(MenuItemButton, option));
      await tester.pumpAndSettle();
      expect(find.byType(MenuItemButton), findsNothing, reason: 'the list closes on a pick');
    }
  }

  Finder inModal(String text) => find.descendant(of: find.byType(JitanSidePanel), matching: find.text(text));
  Finder inPopUp(String text) => find.descendant(of: find.byType(JitanModal), matching: find.text(text));

  testWidgets('save with no companies, then finish without losing employee details', (tester) async {
    await pumpPage(tester);
    await fillDetails(tester);
    await loadWork(tester, all: []);
    await tester.tap(find.widgetWithText(JitanPrimaryButton, 'Add employee').last);
    await tester.pump();
    final (scope, request) = employees.creates.single;
    expect(scope, isNull);
    expect(request.companyIds, isEmpty);
    expect(request.firstName, 'Kevin');
    employees.createSucceeds(employee(2, 'Kevin', 'De Vos', 'KDV'));
    await tester.pump();
    expect(find.textContaining('Employee saved.'), findsOneWidget);
    await tester.tap(find.widgetWithText(JitanPrimaryButton, 'Done'));
    await tester.pump();
    employees.succeed([employee(2, 'Kevin', 'De Vos', 'KDV')]);
    await tester.pumpAndSettle();
    expect(find.byType(JitanSidePanel), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('create a company inside the form and retain the employee draft', (tester) async {
    await pumpPage(tester);
    await fillDetails(tester);
    await loadWork(tester, all: []);
    // The way to a new company is the last row of the open list.
    expect(find.widgetWithText(JitanSecondaryButton, 'Cancel'), findsOneWidget);
    expect(find.text('Add a company'), findsNothing);
    await tester.tap(find.byType(JitanMultiSelectField<int>).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add a company'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Proceq');
    await tester.pump();
    await tester.tap(find.widgetWithText(JitanPrimaryButton, 'Add company'));
    await tester.pumpAndSettle();
    expect(companies.writes, ['create Proceq']);
    await tester.tap(find.widgetWithText(JitanPrimaryButton, 'Add employee').last);
    await tester.pump();
    final (scope, request) = employees.creates.single;
    expect(scope, 9);
    expect(request.companyIds, [9]);
    expect((request.firstName, request.lastName, request.code), ('Kevin', 'De Vos', 'KDV'));
  });

  testWidgets(
    'one page (1634:435): Details and Work, optional marks; a missing field says which, and clears as HR types',
    (tester) async {
      await pumpPage(tester);
      await openAdd(tester);
      expect(companies.calls, [null, null, null], reason: 'the page, the company filter, and Work as the panel opens');
      await loadWork(tester);

      expect(inModal('Details'), findsNothing, reason: 'no headings: the title says it');
      expect(find.widgetWithText(JitanMultiSelectField<int>, 'Companies'), findsOneWidget, reason: 'on the same page');
      for (final gone in ['Step 1 of 3 · Details', 'Employee information', 'Employee type', 'Continue', 'Back']) {
        expect(find.text(gone), findsNothing, reason: gone);
      }
      expect(find.text('Optional', findRichText: true), findsNothing, reason: 'part of the label');
      expect(find.textContaining('Optional', findRichText: true), findsNWidgets(2), reason: 'Phone and Email');

      await tester.tap(find.widgetWithText(JitanPrimaryButton, 'Add employee').last);
      await tester.pump();
      expect(employees.creates, isEmpty, reason: 'nothing is sent with a problem on the page');
      expect(find.text('Enter a first name.'), findsOneWidget);
      expect(find.text('Enter a last name.'), findsOneWidget);
      expect(find.text('Enter an employee code.'), findsOneWidget);

      await tester.enterText(field('First name'), 'K');
      await tester.pump();
      expect(find.text('Enter a first name.'), findsNothing, reason: 'it goes as soon as HR types');
      expect(find.text('Enter a last name.'), findsOneWidget, reason: 'the others stay');
    },
  );

  testWidgets('no Birthday field where the server keeps no birthdays', (tester) async {
    await pumpPage(tester);
    await openAdd(tester);
    expect(field('Birthday'), findsNothing);
  });

  testWidgets('Birthday beside Email (Figma 1773:2): tidied when HR leaves it, refused when no day, sent', (tester) async {
    await pumpPage(tester, birthdays: true);
    await fillDetails(tester);
    await loadWork(tester);
    expect(tester.getRect(field('Birthday')).top, tester.getRect(field('Email')).top, reason: 'side by side');

    await tester.enterText(field('Birthday'), '30 feb');
    await tester.tap(find.widgetWithText(JitanPrimaryButton, 'Add employee').last);
    await tester.pump();
    expect(tester.widget<TextField>(field('Birthday')).decoration!.errorText, 'Enter a day and month, like 14 March.');
    expect(employees.creates, isEmpty);

    await tester.enterText(field('Birthday'), '14 mar');
    await tester.tap(field('Email'));
    await tester.pump();
    expect(tester.widget<TextField>(field('Birthday')).controller!.text, '14 March');

    await tester.tap(find.widgetWithText(JitanPrimaryButton, 'Add employee').last);
    await tester.pump();
    expect(employees.creates.single.$2.birthday, Birthday.of(14, 3));
  });

  testWidgets('a phone without its country code says so in full', (tester) async {
    await pumpPage(tester);
    await fillDetails(tester);
    await loadWork(tester);
    await tester.enterText(field('Phone'), '0470 12 34 56');
    await tester.tap(find.widgetWithText(JitanPrimaryButton, 'Add employee').last);
    await tester.pump();

    final error = tester.widget<TextField>(field('Phone')).decoration!;
    expect(error.errorText, 'Start with + and the country code, like +32 470 12 34 56.');
    expect(error.errorMaxLines, greaterThan(1), reason: 'it wraps instead of being cut off');
  });

  testWidgets('the whole flow: details, work with the hours, the QR, Done', (tester) async {
    await pumpPage(tester);
    await fillDetails(tester);
    await tester.enterText(field('Email'), 'kevin@example.com');
    await loadWork(tester, all: [company(7, 'Almeco'), company(8, 'PCA'), company(9, 'Proceq', active: false)]);

    expect(find.text('Select companies'), findsOneWidget, reason: 'the Employees filter never chooses');
    expect(inModal('Hours'), findsNothing, reason: 'nothing before a group is chosen');
    await tester.tap(
      find
          .descendant(of: find.widgetWithText(JitanMultiSelectField<int>, 'Companies'), matching: find.byType(InkWell))
          .first,
    );
    await tester.pumpAndSettle();
    expect(find.widgetWithText(MenuItemButton, 'Proceq'), findsNothing, reason: 'an inactive company can’t be chosen');
    await tester.tapAt(Offset.zero);
    await tester.pumpAndSettle();

    await choose(tester, 'Companies', ['Almeco', 'PCA']);
    expect(find.text('Select companies'), findsNothing, reason: 'no hint beside the chosen ones');
    await choose(tester, 'Groups', ['White collar']);
    expect(inModal('Mon–Fri 08:00–16:30 · from White collar'), findsOneWidget, reason: 'one group: the hours, plainly');
    await choose(tester, 'Groups', ['Drivers']);
    expect(
      find.widgetWithText(JitanSelectField<int>, 'Hours from'),
      findsOneWidget,
      reason: 'two groups with hours: a choice',
    );

    await tester.tap(find.widgetWithText(JitanSelectField<int>, 'Hours from'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mon–Fri 06:00–14:30 · from Drivers').last);
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(JitanPrimaryButton, 'Add employee').last);
    await tester.pump();
    final (companyId, request) = employees.creates.single;
    expect(companyId, 7);
    expect(
      (request.firstName, request.lastName, request.code, request.email),
      ('Kevin', 'De Vos', 'KDV', 'kevin@example.com'),
    );
    expect(request.companyIds, [7, 8]);
    expect(request.groupIds, [3, 4]);
    expect(request.scheduleGroupId, 4);

    employees.createSucceeds(
      employee(2, 'Kevin', 'De Vos', 'KDV', groups: ['White collar', 'Drivers'], companyIds: [7, 8]),
    );
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    // The panel closed; the QR is in the pop-up (Figma 1771:2).
    expect(find.byType(JitanSidePanel), findsNothing);
    expect(inPopUp('Kevin De Vos is added'), findsOneWidget, reason: '1771:2');
    expect(employees.qrRequests.single, (7, 2, TemporaryQrPurpose.onboarding));
    employees.qrSucceeds(
      'header.payload.signature',
      expiresAt: DateTime.now().toUtc().add(const Duration(minutes: 10)),
    );
    await tester.pump();
    await tester.pump();
    expect(find.byType(JitanQrCode), findsOneWidget);
    expect(inPopUp('Ask Kevin to scan it in the Jitan app.'), findsOneWidget);
    expect(find.text('header.payload.signature'), findsNothing, reason: 'a credential: shown only as a QR');

    await tester.tap(find.widgetWithText(JitanSecondaryButton, 'Done'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(employees.calls.length, 2, reason: 'the list reloads');
    employees.succeed([employee(1, 'Disan', 'Ssebowa', 'SBW'), employee(2, 'Kevin', 'De Vos', 'KDV')]);
    await tester.pump();
    expect(find.text('Kevin De Vos was added. Not set up yet.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('set up closes by itself once the employee is set up', (tester) async {
    await pumpPage(tester);
    await fillDetails(tester);
    await loadWork(tester);
    await choose(tester, 'Companies', ['Almeco']);
    await tester.tap(find.widgetWithText(JitanPrimaryButton, 'Add employee').last);
    await tester.pump();
    employees.createSucceeds(employee(2, 'Kevin', 'De Vos', 'KDV', companyIds: [7]));
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    employees.qrSucceeds('qr', expiresAt: DateTime.now().toUtc().add(const Duration(minutes: 10)));
    await tester.pump();

    await tester.pump(const Duration(seconds: 3));
    employees.detailsSucceed(
      const EmployeeDetails(
        id: 2,
        companyId: 7,
        companyName: 'Almeco',
        firstName: 'Kevin',
        lastName: 'De Vos',
        code: 'KDV',
        groups: [],
        phone: null,
        isActive: true,
        isActivated: true,
      ),
    );
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(inPopUp('Kevin De Vos is added'), findsNothing, reason: 'closed by itself');
    employees.succeed([employee(2, 'Kevin', 'De Vos', 'KDV', activated: true)]);
    await tester.pump();
    expect(find.text('Kevin De Vos is added and set up.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('a taken code is marked under the code, the rest kept', (tester) async {
    await pumpPage(tester);
    await fillDetails(tester);
    await loadWork(tester);
    await choose(tester, 'Companies', ['Almeco']);
    await tester.tap(find.widgetWithText(JitanPrimaryButton, 'Add employee').last);
    await tester.pump();
    employees.createFails(
      const ApiClientException.server(
        409,
        ApiError(code: ApiErrorCode.duplicateEmployeeCode, message: 'x', field: 'code'),
      ),
    );
    await tester.pump();

    expect(find.text('This employee code is already in use.'), findsOneWidget);
    expect(find.text('Kevin'), findsOneWidget, reason: 'the rest of the page is kept');
  });
}
