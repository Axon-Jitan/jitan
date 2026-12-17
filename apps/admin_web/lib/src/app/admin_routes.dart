/// Route paths of the HR/Admin app. Only destinations that are built are
/// listed (ENGINEERING_RULES §31: no dead navigation).
abstract final class AdminRoutes {
  static const checking = '/checking';
  static const accountSetup = '/account-setup';
  static const signIn = '/sign-in';
  static const noAccess = '/no-access';
  static const dashboard = '/dashboard';
  static const companies = '/companies';
  static const employees = '/employees';

  /// Import employees, opened from Employees.
  static const employeeImport = '$employees/import';
  static const locations = '/locations';
  static const groups = '/groups';
  static const timeRecords = '/time-records';
  static const reports = '/reports';
  static const projects = '/projects';
  static const terminals = '/terminals';
  static const visitors = '/visitors';
  static const lists = '/lists';


  /// Employees whose onboarding isn't done (from the Dashboard).
  static const employeesNotSetUp = '$employees?status=not_set_up';

  /// Employees, searching for [code] (from the Dashboard's Needs you).
  static String employeesOf(String code) => Uri(path: employees, queryParameters: {'search': code}).toString();

  /// Locations with Add location open (after adding a company).
  static const addLocation = '$locations?add=new';

  /// Time records of exact days, with a status filter or none (from the
  /// Dashboard).
  /// With [search], only the employees it finds (a person on the Dashboard).
  static String timeRecordsOf({String? status, required DateTime from, required DateTime to, String? search}) => Uri(
    path: timeRecords,
    queryParameters: {'status': ?status, 'from': _date(from), 'to': _date(to), 'search': ?search},
  ).toString();

  /// One project's report, opened in Reports (from the Dashboard; the
  /// period is handed over with `ReportsController.rememberPeriod`).
  static String reportsOfProject(int projectId) => Uri(path: reports, queryParameters: {'project': '$projectId'}).toString();

  static String _date(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}
