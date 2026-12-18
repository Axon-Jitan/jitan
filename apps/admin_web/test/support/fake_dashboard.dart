import 'package:jitan_api_client/jitan_api_client.dart';
import 'package:jitan_models/jitan_models.dart';

/// Today's people at 09:00, as the server orders them: not started,
/// working, finished. Nicolas's start has passed; Sofie started late.
const dashboardPeople = [
  DashboardPerson(
    id: 4,
    firstName: 'Nicolas',
    lastName: 'Lambert',
    code: 'NLA',
    status: DashboardPersonStatus.notStarted,
    plannedStart: '07:30',
    startPassed: true,
  ),
  DashboardPerson(id: 5, firstName: null, lastName: null, code: 'TDU', status: DashboardPersonStatus.notStarted),
  DashboardPerson(
    id: 1,
    firstName: 'Hanne',
    lastName: 'Claes',
    code: 'HCL',
    status: DashboardPersonStatus.working,
    plannedStart: '08:30',
    start: '08:27',
    registeredBy: DashboardRegisteredBy.tablet,
  ),
  DashboardPerson(
    id: 7,
    firstName: 'Sofie',
    lastName: 'Claeys',
    code: 'SCL',
    status: DashboardPersonStatus.working,
    plannedStart: '08:00',
    start: '08:25',
    minutesLate: 25,
    registeredBy: DashboardRegisteredBy.tablet,
  ),
  DashboardPerson(
    id: 6,
    firstName: 'Maxime',
    lastName: 'Leroy',
    code: 'MLE',
    status: DashboardPersonStatus.finished,
    plannedStart: '07:30',
    plannedFinish: '16:00',
    start: '07:28',
    finish: '15:58',
    registeredBy: DashboardRegisteredBy.app,
  ),
];

/// Over and under plan: most over first, most under last.
const dashboardOverUnder = [
  DashboardPeriodPerson(id: 21, firstName: 'Viggo', lastName: 'Aas', code: 'JNY', registeredMinutes: 3120, plannedMinutes: 2400),
  DashboardPeriodPerson(id: 22, firstName: 'Runa', lastName: 'Brekke', code: 'MHO', registeredMinutes: 2880, plannedMinutes: 2400),
  DashboardPeriodPerson(id: 23, firstName: 'Sigrid', lastName: 'Dal', code: 'KVE', registeredMinutes: 2700, plannedMinutes: 2400),
  DashboardPeriodPerson(id: 24, firstName: 'Tor', lastName: 'Eng', code: 'LBO', registeredMinutes: 2425, plannedMinutes: 2400),
  DashboardPeriodPerson(id: 25, firstName: 'Ylva', lastName: 'Fjell', code: 'EDA', registeredMinutes: 2390, plannedMinutes: 2400),
  DashboardPeriodPerson(id: 26, firstName: 'Arne', lastName: 'Gran', code: 'ALI', registeredMinutes: 2160, plannedMinutes: 2400),
  DashboardPeriodPerson(id: 27, firstName: 'Brita', lastName: 'Hov', code: 'PLU', registeredMinutes: 2040, plannedMinutes: 2400),
  DashboardPeriodPerson(id: 28, firstName: 'Odd', lastName: 'Ims', code: 'OBE', registeredMinutes: 1560, plannedMinutes: 2400),
];

const dashboardGroups = [
  DashboardShare(name: 'Blue collar', registeredMinutes: 84720, plannedMinutes: 91200),
  DashboardShare(name: 'White collar', registeredMinutes: 38400, plannedMinutes: 41400),
];

const dashboardCompanies = [
  DashboardShare(name: 'Almeco', registeredMinutes: 100000, plannedMinutes: 110000),
  DashboardShare(name: 'Bouwco', registeredMinutes: 23120, plannedMinutes: 22600),
];

const dashboardProjects = [
  DashboardProject(id: 31, name: 'Havnegade', workedMinutes: 36720, travelMinutes: 1080, people: 6),
  DashboardProject(id: 32, name: 'Nordhavn school', workedMinutes: 23280, travelMinutes: 1320, people: 4),
  DashboardProject(id: 33, name: 'Workshop jobs', workedMinutes: 14400, travelMinutes: 0, people: 1),
];

final dashboardTablets = [
  DashboardTablet(id: 41, name: 'Main entrance', scansToday: 64, lastSeen: DateTime.utc(2026, 10, 31, 7, 58)),
  DashboardTablet(id: 42, name: 'Workshop', scansToday: 0),
];

/// Changes by HR and Admin, newest first; today is 2026-10-31 in the tests.
final dashboardChanges = [
  DashboardChange(kind: 'employee.created', actor: 'Hanne Claes', date: DateTime(2026, 10, 31), time: '08:40', person: 'Odd Ims'),
  DashboardChange(kind: 'schedule.created', actor: 'Hanne Claes', date: DateTime(2026, 10, 30), time: '15:10', name: 'Blue collar'),
  DashboardChange(kind: 'something.unknown', actor: 'Hanne Claes', date: DateTime(2026, 10, 29), time: '10:00'),
];

/// A Dashboard with something in every card.
Dashboard dashboardWith({
  int working = 98,
  int finished = 8,
  int notStarted = 14,
  int employees = 124,
  int employeesSetUp = 109,
  int toReview = 4,
  int corrections = 2,
  int registered = 187620,
  int planned = 192000,
  int travel = 0,
  List<DashboardPerson> people = dashboardPeople,
  List<DashboardPeriodPerson> overUnder = dashboardOverUnder,
  List<DashboardShare> groups = dashboardGroups,
  List<DashboardShare> companies = dashboardCompanies,
  List<DashboardProject> projects = dashboardProjects,
  DashboardBucketSize bucketSize = DashboardBucketSize.day,
  int bars = 7,
  List<DashboardBirthday> birthdays = const [],
  DashboardDayPart dayPart = DashboardDayPart.morning,
  DashboardNeeds needs = const DashboardNeeds(),
  int inactiveEmployees = 3,
  int workplaces = 4,
  int projectLocations = 5,
  List<DashboardTablet>? tablets,
  DashboardVisitors? visitors,
  int newPeople = 2,
  List<DashboardChange>? changes,
}) => Dashboard(
  dayPart: dayPart,
  needs: needs,
  birthdays: birthdays,
  working: working,
  finished: finished,
  notStarted: notStarted,
  people: people,
  overUnder: overUnder,
  groups: groups,
  companies: companies,
  projects: projects,
  employees: employees,
  employeesSetUp: employeesSetUp,
  registeredMinutes: registered,
  plannedMinutes: planned,
  bucketSize: bucketSize,
  buckets: [
    for (var i = 0; i < bars; i++)
      DashboardHoursBucket(
        from: DateTime.utc(2026, 10, 1 + i % 28),
        to: DateTime.utc(2026, 10, 1 + i % 28),
        registeredMinutes: 36000 + i * 600,
        plannedMinutes: 38400,
      ),
  ],
  toReview: toReview,
  correctionsWaiting: corrections,
  travelMinutes: travel,
  inactiveEmployees: inactiveEmployees,
  workplaces: workplaces,
  projectLocations: projectLocations,
  tablets: tablets ?? dashboardTablets,
  visitors: visitors,
  newPeople: newPeople,
  changes: changes ?? dashboardChanges,
);

/// Stand-in for [DashboardApi].
class FakeDashboardApi implements DashboardApi {
  Dashboard answer = dashboardWith();
  ApiClientException? fail;
  final calls = <(DateTime, DateTime)>[];

  @override
  Future<Dashboard> dashboard(DateTime from, DateTime to) async {
    calls.add((from, to));
    if (fail case final failure?) throw failure;
    return answer;
  }
}
