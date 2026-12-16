import 'dart:async';

import 'package:admin_web/src/schedules/schedule_dialog.dart';
import 'package:admin_web/src/schedules/schedule_form_fields.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jitan_core/jitan_core.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../support/fake_schedules_api.dart';

final _blue = groupSchedule(
  1,
  'Blue collar',
  work: workDays([1, 2, 3, 4, 5], '08:00', '16:30'),
  breakDays: breaks([1, 2, 3, 4, 5], '12:00', 30),
);
final _white = groupSchedule(2, 'White collar', status: GroupScheduleStatus.noSchedule);
final _mixed = groupSchedule(3, 'Mixed', status: GroupScheduleStatus.noSingleGroupEmployees);
/// The page the wizard opens over; it is opened from a group's page.
const _host = ValueKey('host');

Future<FakeSchedulesApi> _pump(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1440, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final api = FakeSchedulesApi();
  await tester.pumpWidget(
    TranslationScope(
      translations: Translations.english(),
      child: MaterialApp(
        theme: JitanTheme.light(),
        home: const Scaffold(body: SizedBox(key: _host)),
      ),
    ),
  );
  return api;
}

/// The schedule wizard on its own, for every group.
Future<void> _openAdd(WidgetTester tester, FakeSchedulesApi api) async {
  unawaited(showScheduleDialog(tester.element(find.byKey(_host)), api: api, groups: [_blue, _white, _mixed]));
  await tester.pump();
  api.succeedOptions();
  await tester.pumpAndSettle();
}

/// Picks [group] from the Group line of the Hours card.
Future<void> _chooseGroup(WidgetTester tester, String group) async {
  await tester.tap(find.byType(JitanInlineSelect<int>).first);
  await tester.pumpAndSettle();
  await tester.tap(find.text(group).last);
  await tester.pumpAndSettle();
}

/// The first time chip is Start, the second Finish.
void _pickTime(WidgetTester tester, int index, String time) =>
    tester.widget<ScheduleTimeField>(find.byType(ScheduleTimeField).at(index)).onChanged!(time);

Future<void> _tapDay(WidgetTester tester, String name) async {
  await tester.tap(find.byTooltip(name));
  await tester.pump();
}

/// Save, at the bottom of the one-page form.
Future<void> _save(WidgetTester tester) async {
  await tester.tap(find.widgetWithText(JitanPrimaryButton, 'Save schedule'));
  await tester.pumpAndSettle();
}

VoidCallback? _button(WidgetTester tester, String label) =>
    tester.widget<JitanPrimaryButton>(find.widgetWithText(JitanPrimaryButton, label)).onPressed;

/// White collar, Monday 08:00–16:30 and a 30-minute break.
Future<void> _fillHours(WidgetTester tester) async {
  await _chooseGroup(tester, 'White collar');
  await _tapDay(tester, 'Mon');
  _pickTime(tester, 0, '08:00');
  _pickTime(tester, 1, '16:30');
  tester.widgetList<JitanInlineSelect<int>>(find.byType(JitanInlineSelect<int>)).last.onChanged!(30);
  await tester.pump();
}

void main() {
  testWidgets('Hours and Rules on one page; one save closes it with what was saved', (tester) async {
    final api = await _pump(tester);
    GroupSchedule? saved;
    unawaited(showScheduleDialog(tester.element(find.byKey(_host)), api: api, groups: [_blue, _white, _mixed]).then((s) => saved = s));
    await tester.pump();
    api.succeedOptions();
    await tester.pumpAndSettle();

    expect(find.text('Create schedule'), findsOneWidget);
    for (final section in ['Hours', 'Rules']) {
      expect(find.text(section), findsWidgets, reason: section);
    }
    expect(find.text('Review'), findsNothing, reason: 'no steps any more');
    expect(find.text('Arrival tolerance'), findsOneWidget, reason: 'the rules on the same page');
    expect(_button(tester, 'Save schedule'), isNull, reason: 'no group yet');
    await _fillHours(tester);
    expect(find.byType(ScheduleTimeField), findsNWidgets(2), reason: 'start and finish; no break time');
    expect(find.text('Applies from now to the 3 employees of White collar. Records already registered keep their times.'), findsOneWidget,
        reason: 'above Save');

    api.writeResult = groupSchedule(2, 'White collar', work: workDays([1], '08:00', '16:30'), breakDays: breaks([1], '12:00', 30));
    await tester.tap(find.text('Save schedule'));
    await tester.pumpAndSettle();

    final (method, groupId, request as SetGroupScheduleRequest) = api.writes.single;
    expect((method, groupId), ('setSchedule', 2));
    expect([for (final d in request.workHours.days) (d.dayId, d.start, d.finish)], [(11, '08:00', '16:30')]);
    expect(request.breakMinutes, 30);
    expect(find.text('Create schedule'), findsNothing);
    expect(saved?.group.name, 'White collar', reason: 'the page that opened it says so and reloads');
  });

  testWidgets('the explanations are behind an ⓘ on each line', (tester) async {
    final api = await _pump(tester);
    await _openAdd(tester, api);
    List<String> infos() => [for (final i in tester.widgetList<JitanInfoIcon>(find.byType(JitanInfoIcon))) i.message];

    // Hours: group, work days, hours, break; Rules: arrival, leaving, start
    // and finish rounding, all on one page.
    expect(infos(), hasLength(8));
    expect(infos().first, contains('Example: Blue collar'));
    expect(infos()[3], contains('30 min on 08:00–16:30 is 12:00–12:30'));
    expect(infos()[4], contains('08:04 is on time, 08:06 is late'));
  });

  testWidgets('times are typed in and tidied: "730" becomes "07:30"', (tester) async {
    final api = await _pump(tester);
    await _openAdd(tester, api);
    await _chooseGroup(tester, 'White collar');

    final start = find.descendant(of: find.byType(ScheduleTimeField).first, matching: find.byType(TextField));
    await tester.enterText(start, '730');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.tap(find.text('Work days'));
    await tester.pump();

    expect(find.text('07:30'), findsOneWidget);
  });

  testWidgets('finish before start: Save stops, and the finish is marked', (tester) async {
    final api = await _pump(tester);
    await _openAdd(tester, api);
    await _chooseGroup(tester, 'White collar');
    await _tapDay(tester, 'Mon');
    _pickTime(tester, 0, '16:00');
    _pickTime(tester, 1, '08:00');
    tester.widgetList<JitanInlineSelect<int>>(find.byType(JitanInlineSelect<int>)).last.onChanged!(30);
    await tester.pump();
    await _save(tester);
    expect(find.text('Finish must be after start.'), findsOneWidget);
    expect([for (final f in tester.widgetList<ScheduleTimeField>(find.byType(ScheduleTimeField))) f.failed], [false, true],
        reason: 'the finish is outlined in red');
    expect(api.writes, isEmpty);
  });

  testWidgets('"Set hours per day": a line per chosen day with its own times; and back', (tester) async {
    final api = await _pump(tester);
    await _openAdd(tester, api);
    await _chooseGroup(tester, 'White collar');
    for (final day in ['Mon', 'Tue', 'Wed', 'Thu', 'Fri']) {
      await _tapDay(tester, day);
    }
    _pickTime(tester, 0, '07:30');
    _pickTime(tester, 1, '16:00');
    await tester.pump();

    await tester.tap(find.text('Set hours per day'));
    await tester.pumpAndSettle();
    for (final day in ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday']) {
      expect(find.text(day), findsOneWidget, reason: day);
    }
    expect(find.byType(ScheduleTimeField), findsNWidgets(10), reason: 'start and finish for five days');
    expect(tester.widget<ScheduleTimeField>(find.byType(ScheduleTimeField).at(9)).value, '16:00', reason: 'starts from the shared hours');

    await tester.ensureVisible(find.text('Use the same hours every day'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Use the same hours every day'));
    await tester.pumpAndSettle();
    expect(find.byType(ScheduleTimeField), findsNWidgets(2));
  });

  testWidgets('the panel keeps one size when hours per day open and close', (tester) async {
    final api = await _pump(tester);
    await _openAdd(tester, api);
    Size size() => tester.getSize(find.byType(JitanSidePanel));

    final first = size();
    await _fillHours(tester);
    await tester.tap(find.text('Set hours per day'));
    await tester.pumpAndSettle();
    expect(size(), first, reason: 'hours per day');
    await tester.ensureVisible(find.text('Use the same hours every day'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Use the same hours every day'));
    await tester.pumpAndSettle();
    expect(size(), first);
  });

  testWidgets('choosing a group that has a schedule opens it to edit, filled in (Figma 1707:191)', (tester) async {
    final api = await _pump(tester);
    await _openAdd(tester, api);

    await _chooseGroup(tester, 'Blue collar');
    expect(find.text('Blue collar already has a schedule.'), findsNothing, reason: 'no dead end');
    expect(find.text('Edit schedule'), findsOneWidget);
    expect(find.text('08:00'), findsOneWidget);
    expect(find.text('16:30'), findsOneWidget);
    expect(_button(tester, 'Save schedule'), isNull, reason: 'nothing changed yet');
    await _tapDay(tester, 'Sat');
    expect(_button(tester, 'Save schedule'), isNotNull);
    await _tapDay(tester, 'Sat');
    expect(_button(tester, 'Save schedule'), isNull, reason: 'back as it was');
    expect(find.byType(JitanInlineSelect<int>), findsWidgets, reason: 'the group can still be changed');

    await _chooseGroup(tester, 'White collar');
    expect(find.text('Create schedule'), findsOneWidget, reason: 'a group without one starts empty');
    expect(find.text('08:00'), findsNothing);
  });

  testWidgets('the Group list says which groups have a schedule (Figma 1707:2)', (tester) async {
    final api = await _pump(tester);
    await _openAdd(tester, api);

    await tester.tap(find.text('Choose a group'));
    await tester.pumpAndSettle();
    expect(find.text('Has a schedule'), findsOneWidget, reason: 'Blue collar only');
  });

  testWidgets('round day buttons: chosen days are dark', (tester) async {
    final api = await _pump(tester);
    await _openAdd(tester, api);
    await _chooseGroup(tester, 'White collar');

    await _tapDay(tester, 'Mon');
    await _tapDay(tester, 'Wed');

    final chosen = [
      for (final dot in tester.widgetList<ScheduleDayDot>(find.byType(ScheduleDayDot))) if (dot.selected) dot.name,
    ];
    expect(chosen, ['Mon', 'Wed']);
    expect([for (final dot in tester.widgetList<ScheduleDayDot>(find.byType(ScheduleDayDot))) dot.letter], [
      'M', 'T', 'W', 'T', 'F', 'S', 'S', //
    ]);
  });

  testWidgets('a group nobody is only in is blocked', (tester) async {
    final api = await _pump(tester);
    await _openAdd(tester, api);

    await _chooseGroup(tester, 'Mixed');

    expect(find.text('Add an employee who is only in Mixed first.'), findsOneWidget);
    expect(_button(tester, 'Save schedule'), isNull);
  });

}
