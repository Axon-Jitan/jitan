import 'dart:async';
import 'package:admin_web/src/companies/companies_screen.dart';
import 'package:admin_web/src/locations/locations_screen.dart';
import 'package:admin_web/src/projects/projects_screen.dart';
import 'package:admin_web/src/terminals/terminals_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jitan_core/jitan_core.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';
import '../support/fake_assignments_api.dart';
import '../support/fake_companies_api.dart';
import '../support/fake_employees_api.dart';
import '../support/fake_locations.dart';
import '../support/fake_projects.dart';
import '../support/fake_schedules_api.dart';
import '../support/fake_terminals.dart';

class _Locations extends FakeLocationsApi {
  final result = Completer<List<Location>>();
  @override
  Future<List<Location>> list() => result.future;
}

class _Projects extends FakeProjectsApi {
  final result = Completer<List<ProjectSummary>>();
  @override
  Future<List<ProjectSummary>> list() => result.future;
}

class _Terminals extends FakeTerminalsApi {
  final result = Completer<List<Terminal>>();
  @override
  Future<List<Terminal>> list() => result.future;
}

void main() {
  for (final name in ['Companies', 'Locations', 'Projects', 'Terminals']) {
    testWidgets('$name does not flash list controls before an empty result', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1440, 1024);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final companies = FakeCompaniesApi(),
          locations = _Locations(),
          projects = _Projects(),
          terminals = _Terminals();
      final Widget screen = switch (name) {
        'Companies' => CompaniesScreen(api: companies, employeesApi: FakeEmployeesApi(), assignmentsApi: FakeEmployeeAssignmentsApi(), groupsApi: FakeGroupsApi(), schedulesApi: FakeSchedulesApi()),
        'Locations' => LocationsScreen(api: locations, maps: null),
        'Projects' => ProjectsScreen(
          api: projects,
          locationsApi: locations,
          maps: null,
        ),
        _ => TerminalsScreen(api: terminals),
      };
      await tester.pumpWidget(
        TranslationScope(
          translations: Translations.english(),
          child: MaterialApp(
            theme: JitanTheme.web(),
            home: Scaffold(body: screen),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byType(JitanPrimaryButton), findsNothing);
      expect(find.byType(JitanSearchField), findsNothing);
      final header = tester.getRect(find.byType(JitanPageHeader));
      switch (name) {
        case 'Companies':
          companies.succeed([]);
        case 'Locations':
          locations.result.complete([]);
        case 'Projects':
          projects.result.complete([]);
        case 'Terminals':
          terminals.result.complete([]);
      }
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byType(JitanEmptyPage), findsOneWidget);
      // Nothing is added on Projects (2026-12-16): its empty page has no button.
      expect(find.byType(JitanPrimaryButton), name == 'Projects' ? findsNothing : findsOneWidget);
      expect(find.byType(JitanSearchField), findsNothing);
      expect(tester.getRect(find.byType(JitanPageHeader)), header);
    });
  }
}
