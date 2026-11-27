import 'package:admin_web/src/employees/link_employee_company_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jitan_core/jitan_core.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../support/fake_companies_api.dart';
import '../support/fake_employees_api.dart';

void main() {
  for (final width in [390.0, 1440.0, 2400.0]) {
    testWidgets('link company validates, saves and fits at $width', (tester) async {
      tester.view.physicalSize = Size(width, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final employees = FakeEmployeesApi();
      final companies = FakeCompaniesApi();
      await tester.pumpWidget(
        TranslationScope(
          translations: Translations.english(),
          child: MaterialApp(
            theme: JitanTheme.web(),
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () => showJitanModal<bool>(
                    context,
                    builder: (_) =>
                        LinkEmployeeCompanyDialog(api: employees, companiesApi: companies, employee: employee(42, 'A', 'B', 'AB')),
                  ),
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pump();
      companies.succeed([company(7, 'Almeco')]);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(JitanPrimaryButton, 'Link company'));
      await tester.pump();
      expect(find.text('Choose at least one company'), findsOneWidget);
      expect(employees.firstCompanyLinks, isEmpty);
      await tester.tap(find.byType(JitanSelectField<int>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Almeco').last);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(JitanPrimaryButton, 'Link company'));
      await tester.pumpAndSettle();
      expect(employees.firstCompanyLinks, [(7, 42)]);
      expect(find.byType(LinkEmployeeCompanyDialog), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }
}
