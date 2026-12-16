import 'package:admin_web/src/app/admin_features.dart';
import 'package:admin_web/src/app/admin_services.dart';
import 'package:admin_web/src/auth/admin_session.dart';
import 'package:jitan_api_client/jitan_api_client.dart';

import 'fake_assignments_api.dart';
import 'fake_auth.dart';
import 'fake_companies_api.dart';
import 'fake_dashboard.dart';
import 'fake_employees_api.dart';
import 'fake_group_apis.dart';
import 'fake_locations.dart';
import 'fake_projects.dart';
import 'fake_reports.dart';
import 'fake_schedules_api.dart';
import 'fake_lists.dart';
import 'fake_terminals.dart';
import 'fake_visitors.dart';
import 'fake_time_records_api.dart';

/// [AdminServices] wired to fakes; the fakes stay reachable for assertions.
class TestServices {
  TestServices({AdminSession? session, OnboardingApi? onboardingApi, bool offersVisitors = false}) {
    visitors.offered = offersVisitors;
    final signedIn =
        session ??
        AdminSession.signedIn(
          auth: FakeAuthApi(),
          me: FakeMeApi(),
          companies: AllCompaniesApi(),
          store: MemorySessionStore(),
          account: testAccount,
        );
    services = AdminServices(
        onboardingApi: onboardingApi ?? OnboardingApi(ApiTransport(baseUri: Uri.parse('http://test.invalid/'))),
        recoveryApi: RecoveryApi(ApiTransport(baseUri: Uri.parse('http://test.invalid/'))),
      companiesApi: companies,
      employeesApi: employees,
      groupsApi: groups,
      assignmentsApi: assignments,
      schedulesApi: schedules,
      groupManagementApi: groupManagement,
      groupMembersApi: groupMembers,
      timeRecordsApi: timeRecords,
      scheduleSourceApi: scheduleSource,
      locationsApi: locations,
      reportsApi: reports,
      dashboardApi: dashboard,
      projectsApi: projects,
      terminalsApi: FakeTerminalsApi(),
      visitorsApi: visitors,
      features: AdminFeatures(visitors, signedIn),
      listsApi: FakeListsApi(),
      session: signedIn,
      locationMaps: maps,
    );
  }

  final companies = FakeCompaniesApi();
  final employees = FakeEmployeesApi();
  final groups = FakeGroupsApi();
  final assignments = FakeEmployeeAssignmentsApi();
  final schedules = FakeSchedulesApi();
  final groupManagement = FakeGroupManagementApi();
  final groupMembers = FakeGroupMembersApi();
  final timeRecords = FakeTimeRecordsApi();
  final scheduleSource = FakeScheduleSourceApi();
  final locations = FakeLocationsApi();
  final reports = FakeReportsApi();
  final dashboard = FakeDashboardApi();
  final projects = FakeProjectsApi();
  final visitors = FakeVisitorsApi();
  late final maps = fakeLocationMaps();
  late final AdminServices services;
}
