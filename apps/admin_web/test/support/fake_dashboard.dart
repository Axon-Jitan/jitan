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

/// A longer period's list: furthest under their planned hours first.
const dashboardPeriodPeople = [
  DashboardPeriodPerson(id: 4, firstName: 'Nicolas', lastName: 'Lambert', code: 'NLA', registeredMinutes: 1260, plannedMinutes: 2400),
  DashboardPeriodPerson(id: 5, firstName: null, lastName: null, code: 'TDU', registeredMinutes: 1680, plannedMinutes: 2400),
  DashboardPeriodPerson(id: 1, firstName: 'Hanne', lastName: 'Claes', code: 'HCL', registeredMinutes: 2460, plannedMinutes: 2400),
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
  List<DashboardPeriodPerson>? periodPeople,
  DashboardBucketSize bucketSize = DashboardBucketSize.day,
  int bars = 7,
  List<DashboardBirthday> birthdays = const [],
  DashboardDayPart dayPart = DashboardDayPart.morning,
  DashboardNeeds needs = const DashboardNeeds(),
}) => Dashboard(
  dayPart: dayPart,
  needs: needs,
  birthdays: birthdays,
  working: working,
  finished: finished,
  notStarted: notStarted,
  people: people,
  periodPeople: periodPeople,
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
