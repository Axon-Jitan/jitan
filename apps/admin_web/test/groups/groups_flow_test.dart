import 'package:admin_web/src/app/admin_app.dart';
import 'package:admin_web/src/schedules/schedule_form_fields.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jitan_api_client/jitan_api_client.dart';
import 'package:jitan_core/jitan_core.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../support/fake_group_apis.dart';
import '../support/fake_schedules_api.dart';
import '../support/test_services.dart';

final _blue = groupSchedule(1, 'Blue collar', work: workDays([1, 2, 3, 4, 5], '08:00', '16:30'), breakDays: breaks([1, 2, 3, 4, 5], '12:00', 30));
final _drivers = groupSchedule(3, 'Drivers', status: GroupScheduleStatus.noSingleGroupEmployees);
final _white = groupSchedule(2, 'White collar', status: GroupScheduleStatus.noSchedule);

TestServices _fakes() {
  final fakes = TestServices();
  fakes.groupManagement.groups.addAll([
    groupOverview(1, 'Blue collar', employees: 64),
    groupOverview(2, 'White collar', employees: 60),
    groupOverview(3, 'Drivers', employees: 0),
    groupOverview(4, 'Old', active: false),
  ]);
  fakes.groupMembers.pool.addAll([
    member(11, 'Fabian', 'Peeters', 'FPT', groups: ['White collar']),
    member(12, 'Kevin', 'De Vos', 'KDV', companies: ['PCA']),
  ]);
  return fakes;
}

Future<void> _pump(WidgetTester tester, TestServices fakes, String location) async {
  tester.view.physicalSize = const Size(1440, 1100);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(TranslationScope(
    translations: Translations.english(),
    child: AdminApp(services: fakes.services, initialLocation: '/groups'),
  ));
  await tester.pump();
  fakes.schedules.succeedList([_blue, _white, _drivers]);
  await tester.pumpAndSettle();
  // '/groups/3': the group's panel, opened from its row on the list.
  if (location.startsWith('/groups/')) {
    final id = int.parse(location.split('/').last);
    await _openGroup(tester, fakes, fakes.groupManagement.groups.firstWhere((g) => g.id == id).name);
  }
}

/// A click on [name]'s row opens the group in the side panel.
Future<void> _openGroup(WidgetTester tester, TestServices fakes, String name) async {
  await tester.tap(find.text(name).first);
  await tester.pump();
  await tester.pump();
  fakes.schedules.succeedList([_blue, _white, _drivers]);
  await tester.pumpAndSettle();
}

/// Back to the Employees tab of the open group.
Future<void> _employeesTab(WidgetTester tester) async {
  await tester.tap(find.descendant(of: find.byType(JitanSidePanel), matching: find.text('Employees')));
  await tester.pumpAndSettle();
}

/// The Work hours tab of the open group.
Future<void> _hoursTab(WidgetTester tester) async {
  await tester.tap(find.descendant(of: find.byType(JitanSidePanel), matching: find.text('Work hours')));
  await tester.pumpAndSettle();
}

JitanPrimaryButton _primary(WidgetTester tester, String label) =>
    tester.widget<JitanPrimaryButton>(find.widgetWithText(JitanPrimaryButton, label));

Future<void> _tapPrimary(WidgetTester tester, String label) async {
  await tester.tap(find.widgetWithText(JitanPrimaryButton, label));
  await tester.pumpAndSettle();
}

/// The text fields of the open dialog: the name first, then the search.
Finder _dialogField(int index) => find.descendant(of: find.byWidgetPredicate((w) => w is Dialog || w is JitanSidePanel), matching: find.byType(TextField)).at(index);

/// Create group lists nobody until HR searches: finds [term], ticks [line],
/// and clears the search again, back to the chosen employees.
Future<void> _pick(WidgetTester tester, String term, String line) async {
  await tester.enterText(_dialogField(1), term);
  await tester.pump(const Duration(milliseconds: 350));
  await tester.pumpAndSettle();
  await tester.tap(find.text(line));
  await tester.pump();
  await tester.enterText(_dialogField(1), '');
  await tester.pump(const Duration(milliseconds: 350));
  await tester.pumpAndSettle();
}

/// Chooses the working days by their round buttons.
Future<void> _days(WidgetTester tester, List<String> names) async {
  for (final name in names) {
    await tester.tap(find.byTooltip(name));
    await tester.pump();
  }
}

/// Opens [employee]'s "Hours: …" choice and picks [option].
Future<void> _hoursFrom(WidgetTester tester, String option) async {
  await tester.tap(find.byType(JitanInlineSelect<bool>).first);
  await tester.pumpAndSettle();
  await tester.tap(find.text(option).last);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('the list (1735:2): name, employees, work hours, break; tabs with counts; search', (tester) async {
    final fakes = _fakes();
    await _pump(tester, fakes, '/groups');

    expect(find.text('Groups'), findsWidgets);
    expect(find.text('4'), findsOneWidget, reason: 'the count on the All tab');
    expect(find.text('Status'), findsNothing, reason: 'only an inactive group is tagged');
    expect(find.text('Blue collar'), findsOneWidget);
    expect(find.text('64 employees'), findsOneWidget);
    expect(find.text('Mon–Fri 08:00–16:30'), findsOneWidget);
    for (final header in ['Group', 'Employees', 'Work hours', 'Break']) {
      expect(find.text(header), findsWidgets, reason: header);
    }
    expect(find.text('30 min'), findsOneWidget, reason: 'the break of Blue collar');
    expect(find.text('No work hours yet'), findsNWidgets(3), reason: 'White collar, Drivers, and Old (deactivated)');
    expect(find.text('Different hours'), findsNothing);
    expect(find.byTooltip('Group actions'), findsNothing, reason: 'a row opens the page, which holds the actions');

    await tester.tap(find.text('Inactive').first);
    await tester.pump();
    expect(find.text('Blue collar'), findsNothing);
    expect(find.text('Old'), findsOneWidget);

    await tester.tap(find.text('All'));
    await tester.enterText(find.byType(TextField).first, 'driv');
    await tester.pump();
    expect(find.text('Blue collar'), findsNothing);
    expect(find.text('Drivers'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, 'nobody');
    await tester.pump();
    expect(find.text('No matching groups'), findsOneWidget);
    expect(find.text('Try another name.'), findsOneWidget);
  });

  testWidgets('nothing yet: a calm page with Add group (1558:104)', (tester) async {
    final fakes = TestServices();
    await _pump(tester, fakes, '/groups');

    expect(find.text('No groups yet'), findsOneWidget);
    expect(find.widgetWithText(JitanPrimaryButton, 'Add group'), findsOneWidget, reason: 'one button, not two');
  });

  testWidgets('Create group, one page: name and employees, hours, rules; saved together', (tester) async {
    final fakes = _fakes();
    await _pump(tester, fakes, '/groups');

    await _tapPrimary(tester, 'Add group');
    fakes.schedules.succeedOptions();
    await tester.pumpAndSettle();
    for (final section in ['Group', 'Hours', 'Rules']) {
      expect(find.text(section), findsWidgets, reason: section);
    }
    expect(find.text('Review'), findsNothing, reason: 'no steps any more');
    expect(find.text('Continue'), findsNothing);
    expect(_primary(tester, 'Create group').onPressed, isNull, reason: 'no name yet');
    await tester.enterText(_dialogField(0), '  Van drivers ');
    await tester.pump();
    expect(fakes.groupMembers.calls, isEmpty, reason: 'nobody is listed until HR searches');
    expect(find.text('Fabian Peeters · FPT'), findsNothing);
    expect(_primary(tester, 'Create group').onPressed, isNotNull, reason: 'a name is enough: employees and hours are optional');

    await tester.enterText(_dialogField(1), 'fab');
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
    expect(fakes.groupMembers.calls, contains('candidates new fab'), reason: 'the group does not exist yet');
    expect(find.text('Kevin De Vos · KDV'), findsNothing, reason: 'only the matches');
    await _pick(tester, 'fab', 'Fabian Peeters · FPT');
    expect(find.text('Fabian Peeters · FPT'), findsOneWidget, reason: 'at rest, the chosen employees');
    expect(find.text('Also in White collar'), findsOneWidget);
    expect(
      find.text('Everyone keeps their current hours. Set the hours of Van drivers below, or leave them empty for later.'),
      findsOneWidget,
      reason: 'Fabian keeps White collar hours by default',
    );
    expect(find.text('Hours: White collar'), findsOneWidget, reason: 'his choice, on his line');
    await _pick(tester, 'kev', 'Kevin De Vos · KDV');
    expect(find.text('2 chosen'), findsOneWidget);
    await _hoursFrom(tester, 'Hours: Van drivers');

    // Hours: begun, so they must be complete.
    expect(find.text('Optional: leave empty to set the hours on the group page later.'), findsOneWidget);
    await _days(tester, ['Mon', 'Tue', 'Wed', 'Thu', 'Fri']);
    expect(_primary(tester, 'Create group').onPressed, isNull, reason: 'days chosen but no times yet');
    final times = tester.widgetList<ScheduleTimeField>(find.byType(ScheduleTimeField)).toList();
    times[0].onChanged!('08:00');
    times[1].onChanged!('07:30');
    await tester.pump();
    expect(find.text('Finish must be after the start'), findsOneWidget);
    tester.widgetList<ScheduleTimeField>(find.byType(ScheduleTimeField)).toList()[1].onChanged!('16:30');
    tester.widgetList<JitanInlineSelect<int>>(find.byType(JitanInlineSelect<int>)).last.onChanged!(30);
    await tester.pump();

    // Rules, on the same page: checked when saving.
    final arrival = find.descendant(of: find.byType(ScheduleMinutesChip).first, matching: find.byType(TextField));
    await tester.ensureVisible(arrival);
    await tester.enterText(arrival, '99');
    await tester.pump();
    await _tapPrimary(tester, 'Create group');
    expect(find.textContaining('Enter 0 to'), findsOneWidget, reason: 'beyond the allowed tolerance');
    expect(fakes.groupManagement.created, isNull);
    await tester.enterText(arrival, '5');
    await tester.pump();
    tester.widget<ScheduleRoundingSelect>(find.byType(ScheduleRoundingSelect).first).onChanged!(
      const ScheduleRounding(intervalMinutes: 90, roundUp: true),
    );
    await tester.pump();
    expect(find.text('Applies from now. You can change the hours later on the group page.'), findsOneWidget, reason: 'above the button');
    await tester.tap(find.widgetWithText(JitanPrimaryButton, 'Create group'));
    await tester.pump();
    await tester.pump();

    expect(fakes.groupManagement.calls, contains('create Van drivers 11,12'));
    final sent = fakes.groupManagement.created!;
    expect(sent.followEmployeeIds, [11], reason: 'Fabian uses the new hours');
    expect(sent.schedule!.breakMinutes, 30);
    expect((sent.schedule!.workHours.arrivalToleranceMinutes, sent.schedule!.workHours.startRounding?.intervalMinutes), (5, 90));
    expect([for (final d in sent.schedule!.workHours.days) (d.start, d.finish)], List.filled(5, ('08:00', '16:30')));
    fakes.schedules.succeedList([_blue, _white, _drivers]);
    await tester.pumpAndSettle();
    expect(find.text('Group Van drivers created.'), findsOneWidget);
    expect(find.text('5'), findsOneWidget, reason: 'the new group is in the list: the count on the All tab');
    expect(fakes.groupManagement.calls.where((c) => c == 'overview'), hasLength(2), reason: 'the list reloads');
  });

  testWidgets('a duplicate name found at the save is shown under the name', (tester) async {
    final fakes = _fakes();
    fakes.groupManagement.failNext =
        const ApiClientException.server(409, ApiError(code: ApiErrorCode.duplicateGroupName, message: 'x', field: 'name'));
    await _pump(tester, fakes, '/groups');

    await _tapPrimary(tester, 'Add group');
    fakes.schedules.succeedOptions();
    await tester.pumpAndSettle();
    await tester.enterText(_dialogField(0), 'Blue collar');
    await tester.pump();
    await _pick(tester, 'kev', 'Kevin De Vos · KDV');
    await _days(tester, ['Mon']);
    final times = tester.widgetList<ScheduleTimeField>(find.byType(ScheduleTimeField)).toList();
    times[0].onChanged!('08:00');
    times[1].onChanged!('16:30');
    tester.widgetList<JitanInlineSelect<int>>(find.byType(JitanInlineSelect<int>)).last.onChanged!(30);
    await tester.pump();
    await _tapPrimary(tester, 'Create group');

    expect(find.text('A group with this name already exists.'), findsOneWidget);
  });

  testWidgets('the group page: Rename waits for a change; deactivating a group with employees says why not', (tester) async {
    final fakes = _fakes();
    await _pump(tester, fakes, '/groups/2');

    await tester.tap(find.text('Deactivate'));
    await tester.pumpAndSettle();
    expect(find.text('White collar still has employees'), findsOneWidget, reason: '1558:567');
    expect(find.text('Remove or move its 60 employees first, then deactivate the group.'), findsOneWidget);
    await tester.tap(find.widgetWithText(JitanPrimaryButton, 'OK'));
    await tester.pumpAndSettle();
    expect(fakes.groupManagement.calls, isNot(contains('deactivate 2')));

    await tester.tap(find.widgetWithText(JitanSecondaryButton, 'Rename'));
    await tester.pumpAndSettle();
    expect(_primary(tester, 'Save').onPressed, isNull, reason: 'nothing changed yet');
    await tester.enterText(_dialogField(0), 'White');
    await tester.pump();
    await tester.tap(find.widgetWithText(JitanPrimaryButton, 'Save'));
    await tester.pump();
    await tester.pump();
    fakes.schedules.succeedList([_blue, _white, _drivers]);
    await tester.pumpAndSettle();

    expect(fakes.groupManagement.calls, contains('rename 2 White'));
    expect(find.text('Group renamed to White.'), findsOneWidget);
  });

  testWidgets('the group page: members with their companies; Remove asks; nobody only in it means no hours of its own', (tester) async {
    final fakes = _fakes();
    fakes.groupMembers.byGroup[3] = [member(11, 'Fabian', 'Peeters', 'FPT', groups: ['Drivers', 'White collar'])];
    await _pump(tester, fakes, '/groups/3');

    expect(find.text('Drivers'), findsWidgets);
    expect(find.text('Active · 1 employee'), findsOneWidget);
    expect(find.text('Fabian Peeters'), findsOneWidget);
    expect(find.text('FPT'), findsOneWidget);
    expect(find.text('Other groups'), findsNothing, reason: 'only the exceptions are said');
    await _hoursTab(tester);
    expect(find.text('Every employee here is also in another group, so this group has no work hours of its own yet.'), findsOneWidget);
    await _employeesTab(tester);

    // Remove shows while the row is hovered.
    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.addPointer(location: tester.getCenter(find.text('Fabian Peeters')));
    await tester.pump();
    await tester.tap(find.text('Remove'));
    await tester.pumpAndSettle();
    expect(find.text('Remove Fabian Peeters from Drivers?'), findsOneWidget);
    await tester.tap(find.widgetWithText(JitanPrimaryButton, 'Remove'));
    await tester.pump();
    await tester.pump();
    fakes.schedules.succeedList([_blue, _white, _drivers]);
    await tester.pumpAndSettle();

    expect(fakes.groupMembers.calls, contains('remove 3 11'));
    expect(find.text('Fabian Peeters removed from Drivers.'), findsOneWidget);
    expect(find.text('Add the employees who work these hours.'), findsOneWidget);
    await _hoursTab(tester);
    expect(find.text('Set the days, hours and break the employees of this group work.'), findsOneWidget);
  });

  testWidgets('the group page opens the schedule wizard on the working hours, the group already known', (tester) async {
    final fakes = _fakes();
    await _pump(tester, fakes, '/groups/2');
    await _hoursTab(tester);

    await tester.tap(find.widgetWithText(JitanPrimaryButton, 'Set work hours'));
    await tester.pump();
    fakes.schedules.succeedOptions();
    await tester.pumpAndSettle();

    expect(find.text('Create schedule'), findsOneWidget, reason: 'a new schedule, not an edit');
    expect(find.text('Work days'), findsOneWidget, reason: 'the hours at once');
    expect(find.text('White collar'), findsWidgets, reason: 'the group under the title, not picked');
    expect(find.byType(JitanInlineSelect<int>), findsOneWidget, reason: 'only the break');
    expect(find.widgetWithText(JitanSecondaryButton, 'Cancel'), findsOneWidget, reason: 'no step to go back to');
  });

  testWidgets('a configured group shows its hours on the Work hours tab (1741:52)', (tester) async {
    final fakes = _fakes();
    await _pump(tester, fakes, '/groups/1');
    expect(find.text('Mon–Fri'), findsNothing, reason: 'the employees open first');
    await _hoursTab(tester);

    expect(find.text('Mon–Fri'), findsOneWidget);
    expect(find.text('08:00 – 16:30'), findsOneWidget);
    expect(find.text('30 min'), findsWidgets, reason: 'here, and on the list behind');
    expect(find.text('5 min · 5 min'), findsOneWidget);
    expect(find.text('Up · Down, 15 min'), findsOneWidget);
    expect(find.text('Monday'), findsNothing, reason: 'no day-by-day list');
    expect(find.text('Edit'), findsOneWidget);
  });

  testWidgets('the group page is where hours are removed: Remove break asks, sends, and a toast follows', (tester) async {
    final fakes = _fakes();
    await _pump(tester, fakes, '/groups/1');
    await _hoursTab(tester);

    expect(find.text('Remove hours'), findsOneWidget);
    await tester.tap(find.text('Remove break'));
    await tester.pumpAndSettle();
    expect(find.text('Remove the break of Blue collar?'), findsOneWidget);
    expect(fakes.schedules.writes, isEmpty, reason: 'asked first');

    await tester.tap(find.widgetWithText(JitanPrimaryButton, 'Remove break'));
    await tester.pump();
    await tester.pump();
    await tester.pump();
    expect(fakes.schedules.writes.single.$1, 'removeBreaks');
    expect(fakes.schedules.writes.single.$2, 1);
    fakes.schedules.succeedList([groupSchedule(1, 'Blue collar', work: workDays([1, 2, 3, 4, 5], '08:00', '16:30')), _white, _drivers]);
    await tester.pumpAndSettle();

    expect(find.text('Break removed from Blue collar.'), findsOneWidget);
    expect(find.text('No break'), findsOneWidget);
    expect(find.text('Remove break'), findsNothing, reason: 'nothing left to remove');
    expect(find.text('Remove hours'), findsOneWidget);
  });

  testWidgets('a group without hours, and an inactive one, offer nothing to remove', (tester) async {
    final fakes = _fakes();
    await _pump(tester, fakes, '/groups/2');
    await _hoursTab(tester);

    expect(find.text('Set work hours'), findsOneWidget);
    expect(find.text('Remove hours'), findsNothing);
    expect(find.text('Remove break'), findsNothing);
  });

  testWidgets('the list tags a group whose employees have different hours', (tester) async {
    final fakes = _fakes();
    await tester.pumpWidget(TranslationScope(
      translations: Translations.english(),
      child: AdminApp(services: fakes.services, initialLocation: '/groups'),
    ));
    await tester.pump();
    fakes.schedules.succeedList([
      groupSchedule(
        1,
        'Blue collar',
        status: GroupScheduleStatus.employeesDiffer,
        variants: [
          ScheduleVariant(employeeCount: 2, workDays: workDays([1], '08:00', '16:00'), breaks: const []),
          ScheduleVariant(employeeCount: 1, workDays: workDays([1], '09:00', '17:00'), breaks: const []),
        ],
      ),
      _white,
      _drivers,
    ]);
    await tester.pumpAndSettle();

    expect(find.text('Different hours'), findsOneWidget, reason: 'a tag after the name');
  });

  testWidgets('the group panel (1740:2): only the exceptions are said; someone in two groups without hours is chosen here', (tester) async {
    final fakes = _fakes();
    fakes.groupMembers.byGroup[1] = [
      member(11, 'Fabian', 'Peeters', 'FPT', groups: ['Blue collar', 'White collar']),
      member(12, 'Kevin', 'De Vos', 'KDV', groups: ['Blue collar'], hoursFromGroupId: 1, hoursFromGroup: 'Blue collar'),
      member(13, 'Ann', 'Maes', 'AMS', groups: ['Blue collar', 'Drivers'], hoursFromGroupId: 3, hoursFromGroup: 'Drivers'),
    ];
    fakes.scheduleSource.groups = const [GroupSummary(id: 1, name: 'Blue collar'), GroupSummary(id: 2, name: 'White collar')];
    await _pump(tester, fakes, '/groups');

    // A row opens the group's page.
    await tester.tap(find.text('Blue collar').first);
    await tester.pump();
    await tester.pump();
    fakes.schedules.succeedList([_blue, _white, _drivers]);
    await tester.pumpAndSettle();

    expect(find.text('Active · 3 employees · 1 to look at'), findsOneWidget);
    expect(find.text('This group'), findsNothing, reason: 'Kevin: nothing to say');
    expect(find.text('Drivers’s hours'), findsOneWidget, reason: 'Ann works another group’s hours');
    expect(find.byType(JitanSidePanel), findsOneWidget, reason: 'a panel over the list, not a page of its own');
    expect(find.text('Groups'), findsWidgets, reason: 'the list stays behind it');
    expect(find.text('Almeco'), findsNWidgets(3), reason: 'the company on each line');
    expect(find.textContaining('has no work hours'), findsNothing, reason: 'no band; it is said on the line');

    await tester.tap(find.text('Choose their hours'));
    await tester.pumpAndSettle();
    expect(find.text('Where do Fabian Peeters’s hours come from?'), findsOneWidget);
    expect(find.text('Mon–Fri 08:00–16:30'), findsWidgets, reason: 'Blue collar, with its hours');
    expect(fakes.scheduleSource.calls, ['get 7/11'], reason: 'in the company of the employee');
    await tester.tap(find.widgetWithText(JitanPrimaryButton, 'Use these hours'));
    await tester.pump();
    await tester.pump();
    expect(fakes.scheduleSource.calls.last, 'set 7/11 1', reason: 'this group, suggested');
    fakes.schedules.succeedList([_blue, _white, _drivers]);
    await tester.pumpAndSettle();
    expect(find.text('Fabian Peeters now works the Blue collar hours.'), findsOneWidget);

    // Search narrows the employees.
    await tester.enterText(find.widgetWithText(TextField, 'Search employees'), 'kev');
    await tester.pump();
    expect(find.text('Fabian Peeters'), findsNothing);
    expect(find.text('Kevin De Vos'), findsOneWidget);
  });

  testWidgets('an empty group asks to confirm; an inactive group says so and offers Reactivate (1558:409)', (tester) async {
    final fakes = _fakes();
    await _pump(tester, fakes, '/groups/3');

    await tester.tap(find.text('Deactivate'));
    await tester.pumpAndSettle();
    expect(find.text('Deactivate Drivers?'), findsOneWidget);
    expect(find.text('The group can no longer be chosen. You can reactivate it later.'), findsOneWidget);
    await tester.tap(find.widgetWithText(JitanPrimaryButton, 'Deactivate'));
    await tester.pump();
    await tester.pump();
    expect(fakes.groupManagement.calls, contains('deactivate 3'));
    fakes.schedules.succeedList([_blue, _white, _drivers]);
    await tester.pumpAndSettle();
    expect(find.text('Drivers deactivated.'), findsOneWidget);

    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    await _openGroup(tester, fakes, 'Old');
    expect(find.text('Inactive · no employees'), findsOneWidget);
    expect(find.text('This group is inactive. Reactivate it to add employees or change its hours.'), findsOneWidget);
    expect(find.widgetWithText(JitanSecondaryButton, 'Add employees'), findsNothing);
    await tester.tap(find.widgetWithText(JitanPrimaryButton, 'Reactivate'));
    await tester.pump();
    await tester.pump();
    expect(fakes.groupManagement.calls, contains('reactivate 4'));
  });

  testWidgets('Create group keeps one size as the hours fill in', (tester) async {
    final fakes = _fakes();
    await _pump(tester, fakes, '/groups');
    await _tapPrimary(tester, 'Add group');
    fakes.schedules.succeedOptions();
    await tester.pumpAndSettle();
    Size size() => tester.getSize(find.byType(JitanSidePanel));
    final first = size();
    await tester.enterText(_dialogField(0), 'Drivers');
    await tester.pump();
    await _days(tester, ['Mon']);
    final times = tester.widgetList<ScheduleTimeField>(find.byType(ScheduleTimeField)).toList();
    times[0].onChanged!('08:00');
    times[1].onChanged!('16:30');
    tester.widgetList<JitanInlineSelect<int>>(find.byType(JitanInlineSelect<int>)).last.onChanged!(30);
    await tester.pump();
    expect(size(), first);
  });

  testWidgets('Create group: a click outside the dialog changes nothing', (tester) async {
    final fakes = _fakes();
    await _pump(tester, fakes, '/groups');
    await _tapPrimary(tester, 'Add group');
    await tester.enterText(_dialogField(0), 'Drivers');
    await tester.pump();
    await _pick(tester, 'kev', 'Kevin De Vos · KDV');

    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    expect(find.text('Create group'), findsWidgets, reason: 'a click outside does not close the dialog');
    expect(find.text('1 chosen'), findsOneWidget, reason: 'nothing lost');
  });

  testWidgets('Create group where everyone keeps their hours, hours left empty', (tester) async {
    final fakes = _fakes();
    await _pump(tester, fakes, '/groups');
    await _tapPrimary(tester, 'Add group');
    fakes.schedules.succeedOptions();
    await tester.pumpAndSettle();
    await tester.enterText(_dialogField(0), 'Testing');
    await tester.pump();
    await _pick(tester, 'fab', 'Fabian Peeters · FPT');
    expect(find.text('Hours: White collar'), findsOneWidget);
    expect(find.text('Work days'), findsOneWidget, reason: 'the hours on the same page');

    await tester.tap(find.widgetWithText(JitanPrimaryButton, 'Create group'));
    await tester.pump();
    await tester.pump();

    final sent = fakes.groupManagement.created!;
    expect((sent.name, sent.schedule), ('Testing', null));
    expect(sent.employeeIds, [11]);
    expect(sent.followEmployeeIds, isEmpty, reason: 'Fabian keeps White collar hours');
  });

  testWidgets('keeping existing hours still allows setting the group hours and rules', (tester) async {
    final fakes = _fakes();
    await _pump(tester, fakes, '/groups');
    await _tapPrimary(tester, 'Add group');
    fakes.schedules.succeedOptions();
    await tester.pumpAndSettle();
    await tester.enterText(_dialogField(0), 'Testing');
    await tester.pump();
    await _pick(tester, 'fab', 'Fabian Peeters · FPT');
    await _days(tester, ['Mon']);
    final times = tester.widgetList<ScheduleTimeField>(find.byType(ScheduleTimeField)).toList();
    times[0].onChanged!('08:00');
    times[1].onChanged!('16:30');
    tester.widgetList<JitanInlineSelect<int>>(find.byType(JitanInlineSelect<int>)).last.onChanged!(30);
    await tester.pump();
    expect(find.text('Arrival tolerance'), findsOneWidget);
    expect(fakes.groupManagement.created, isNull, reason: 'nothing is saved before Create group');
    await tester.tap(find.widgetWithText(JitanPrimaryButton, 'Create group'));
    await tester.pump();
    await tester.pump();
    expect(fakes.groupManagement.created!.schedule, isNotNull);
    expect(fakes.groupManagement.created!.followEmployeeIds, isEmpty,
        reason: 'configuring hours must not silently change existing assignments');
  });

  testWidgets('Create group with only a name: employees and hours left empty', (tester) async {
    final fakes = _fakes();
    await _pump(tester, fakes, '/groups');
    await _tapPrimary(tester, 'Add group');
    fakes.schedules.succeedOptions();
    await tester.pumpAndSettle();
    await tester.enterText(_dialogField(0), 'Cleaners');
    await tester.pump();
    expect(_primary(tester, 'Create group').onPressed, isNotNull, reason: 'employees and hours are optional');
    await tester.tap(find.widgetWithText(JitanPrimaryButton, 'Create group'));
    await tester.pump();
    await tester.pump();

    final sent = fakes.groupManagement.created!;
    expect(sent.name, 'Cleaners');
    expect(sent.employeeIds, isEmpty);
    expect(sent.schedule, isNull);
  });

  testWidgets('Add employees on a group with hours (1555:162): "Hours: Blue collar" is sent for that employee', (tester) async {
    final fakes = _fakes();
    await _pump(tester, fakes, '/groups/1');

    await tester.tap(find.widgetWithText(JitanSecondaryButton, 'Add employees'));
    await tester.pumpAndSettle();
    expect(find.text('Hours: White collar'), findsNothing, reason: 'only on a ticked line');
    await tester.tap(find.text('Fabian Peeters · FPT'));
    await tester.pump();
    expect(find.text('Hours: White collar'), findsOneWidget, reason: 'Fabian is in White collar');
    await _hoursFrom(tester, 'Hours: Blue collar');
    await tester.tap(find.widgetWithText(JitanPrimaryButton, 'Add 1 employee'));
    await tester.pump();
    await tester.pump();

    expect(fakes.groupMembers.calls, contains('add 1 11 follow 11'));
  });
}
