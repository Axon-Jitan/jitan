import 'dart:async';

import 'package:employee_mobile/src/activity/activity_controller.dart';
import 'package:employee_mobile/src/activity/switch_kind.dart';
import 'package:employee_mobile/src/activity/switch_row.dart';
import 'package:employee_mobile/src/activity/switch_activity_screen.dart';
import 'package:employee_mobile/src/home/home_project_row.dart';
import 'package:employee_mobile/src/home/home_day_split.dart';
import 'package:employee_mobile/src/widgets/phone_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jitan_api_client/jitan_api_client.dart';
import 'package:jitan_core/jitan_core.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

final _since = DateTime.utc(2026, 10, 22, 6);
final _towers = MyProject(id: 1, name: 'P-1057 Cooling towers', isClient: true, placeName: 'Engis', lastUsed: _since);
const _workshop = MyProject(id: 2, name: 'P-0990 Clean the workshop', isClient: false, placeName: 'Almeco');
const _roof = MyProject(id: 3, name: 'P-1071 Roof repairs', isClient: true, placeName: 'Tournai');

class _FakeActivityApi implements ActivityApi {
  _FakeActivityApi(this.answer);

  MyActivity answer;
  ApiClientException? fail;

  /// A switch waits for this before it answers.
  Completer<void>? wait;
  final switches = <SwitchActivityRequest>[];

  @override
  Future<MyActivity> mine() async {
    if (fail case final failure?) throw failure;
    return answer;
  }

  @override
  Future<MyActivity> registerTrip(TripRequest request) async => answer;

  @override
  Future<MyActivity> switchTo(SwitchActivityRequest request) async {
    await wait?.future;
    if (fail case final failure?) throw failure;
    switches.add(request);
    return answer;
  }
}

MyActivity _on(MyProject? project, {ActivityKind kind = ActivityKind.clientOnSite}) => MyActivity(
  enabled: true,
  current: CurrentActivity(kind: kind, since: _since, project: project),
  projects: [_towers, _workshop, _roof],
  companies: const [MyCompany(id: 7, name: 'Almeco', isDefault: true)],
);

Future<void> _show(WidgetTester tester, Widget child) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    TranslationScope(
      translations: Translations.english(),
      child: MaterialApp(theme: JitanTheme.light(), home: child),
    ),
  );
  await tester.pump();
}

void main() {
  test('switched off, or nothing to show: no card', () async {
    final off = ActivityController(_FakeActivityApi(MyActivity.disabled));
    await off.load();
    expect(off.showsCard, isFalse);

    final nothing = ActivityController(
      _FakeActivityApi(
        const MyActivity(
          enabled: true,
          projects: [],
          companies: [MyCompany(id: 7, name: 'Almeco', isDefault: true)],
        ),
      ),
    );
    await nothing.load();
    expect(nothing.showsCard, isFalse);
  });

  test('a saved switch tells Home, so the totals follow', () async {
    var told = 0;
    final controller = ActivityController(_FakeActivityApi(_on(_towers)), onSwitched: () => told++);

    await controller.switchTo(kind: ActivityKind.transport, projectId: _towers.id);

    expect(told, 1);
  });

  test('a failed load keeps Home working', () async {
    final api = _FakeActivityApi(_on(_towers))..fail = const ApiClientException.network('offline');
    final controller = ActivityController(api);

    await controller.load();

    expect(controller.showsCard, isFalse);
  });

  testWidgets('the Home project row shows the project, what they do on it and since when; the whole row switches (Figma 1901:254)', (tester) async {
    var switched = 0;
    await _show(
      tester,
      Scaffold(
        body: HomeProjectRow(
          activity: CurrentActivity(kind: ActivityKind.clientOnSite, since: _since, project: _towers),
          onSwitch: () => switched++,
        ),
      ),
    );

    expect(find.text('P-1057 Cooling towers'), findsOneWidget);
    final since = _since.toLocal();
    final hhmm = '${since.hour.toString().padLeft(2, '0')}:${since.minute.toString().padLeft(2, '0')}';
    expect(find.text('Client · On site · since $hhmm'), findsOneWidget);
    expect(find.byIcon(Icons.swap_horiz), findsOneWidget, reason: 'the switch sign, no white box');
    expect(find.text('Switch'), findsNothing);
    await tester.tap(find.text('P-1057 Cooling towers'));
    expect(switched, 1);
    final sign = tester.widget<Container>(find.ancestor(of: find.byIcon(Icons.swap_horiz), matching: find.byType(Container)).first);
    expect((sign.decoration! as BoxDecoration).color, JitanColors.inputFill);
  });

  group('the day’s work (Figma 1836:313)', () {
    testWidgets('two kinds of work: a thin bar and one line, the figures and "Whole day"; travel is not part of it (Figma 1901:254)', (tester) async {
      const breakdown = ActivityBreakdown(clientMinutes: 185, internalMinutes: 73, transportMinutes: 42, trips: 1);
      expect(HomeDaySplit.shows(breakdown), isTrue);
      await _show(tester, Scaffold(body: HomeDaySplit(breakdown: breakdown, onOpenDay: () {})));
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.text('Today'), findsNothing, reason: 'no heading');
      expect(find.text('Whole day'), findsOneWidget);
      final line = find.text('Client 3h 05m · Internal 1h 13m', findRichText: true);
      expect(line, findsOneWidget);
      expect(find.textContaining('Other', findRichText: true), findsNothing, reason: 'no time in it');
      expect(find.textContaining('42', findRichText: true), findsNothing, reason: 'travel stays in the line under the total and the timeline');
      expect(tester.getCenter(line).dy, closeTo(tester.getCenter(find.text('Whole day')).dy, 0.5), reason: 'one line');
      expect(tester.getTopLeft(line).dx, lessThan(tester.getTopLeft(find.text('Whole day')).dx));
    });

    testWidgets('three kinds of work: one row per kind, name and time, and "Whole day" under them at the right (Figma 1921:3)', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      const breakdown = ActivityBreakdown(clientMinutes: 185, internalMinutes: 133, otherMinutes: 132);
      await _show(tester, Scaffold(body: HomeDaySplit(breakdown: breakdown, onOpenDay: () {})));
      await tester.pump(const Duration(milliseconds: 400));

      for (final (name, time) in [('Client work', '3h 05m'), ('Internal work', '2h 13m'), ('Other work', '2h 12m')]) {
        expect(find.text(name), findsOneWidget);
        expect(find.text(time), findsOneWidget);
        expect(tester.getCenter(find.text(time)).dy, closeTo(tester.getCenter(find.text(name)).dy, 0.5), reason: 'one row');
      }
      expect(find.textContaining('·', findRichText: true), findsNothing, reason: 'not one line');
      expect(tester.getTopLeft(find.text('Whole day')).dy, greaterThan(tester.getBottomLeft(find.text('Other work')).dy));
      expect(tester.getTopRight(find.text('Whole day')).dx, greaterThan(300), reason: 'at the right');
    });

    testWidgets('other work is the one part in amber', (tester) async {
      const breakdown = ActivityBreakdown(clientMinutes: 300, otherMinutes: 50);
      await _show(tester, Scaffold(body: HomeDaySplit(breakdown: breakdown, onOpenDay: () {})));
      await tester.pump(const Duration(milliseconds: 400));

      final colors = [
        for (final box in tester.widgetList<Container>(find.byType(Container)))
          if (box.decoration case BoxDecoration(:final color?) when box.constraints?.maxHeight == 4) color,
      ];
      expect(colors, [JitanColors.ink, JitanColors.warning]);
      expect(find.textContaining('Other 0h 50m', findRichText: true), findsOneWidget, reason: 'Home’s usual format');
    });

    testWidgets('one kind of work on two projects: the projects as rows, most time first (Figma 1836:313)', (tester) async {
      const breakdown = ActivityBreakdown(
        internalMinutes: 258,
        projects: [
          ProjectMinutes(name: 'P-0990 Clean the workshop', minutes: 190),
          ProjectMinutes(name: 'P-1102 Maintenance', minutes: 68),
        ],
      );
      expect(HomeDaySplit.shows(breakdown), isTrue);
      await _show(tester, Scaffold(body: HomeDaySplit(breakdown: breakdown, onOpenDay: () {})));
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.text('P-0990 Clean the workshop'), findsOneWidget);
      expect(find.text('3h 10m'), findsOneWidget);
      expect(find.text('P-1102 Maintenance'), findsOneWidget);
      expect(find.text('1h 08m'), findsOneWidget);
      expect(find.textContaining('Internal work'), findsNothing, reason: 'one kind says nothing new');
    });

    testWidgets('a fourth project and later share one line', (tester) async {
      const breakdown = ActivityBreakdown(
        internalMinutes: 300,
        projects: [
          ProjectMinutes(name: 'A', minutes: 120),
          ProjectMinutes(name: 'B', minutes: 90),
          ProjectMinutes(name: 'C', minutes: 60),
          ProjectMinutes(name: 'D', minutes: 30),
        ],
      );
      await _show(tester, Scaffold(body: HomeDaySplit(breakdown: breakdown, onOpenDay: () {})));
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.text('Other projects'), findsOneWidget);
      expect(find.text('1h 30m'), findsNWidgets(2), reason: 'B, and C + D together');
      expect(find.text('C'), findsNothing);
    });

    test('one kind of work says nothing new: no card', () {
      expect(HomeDaySplit.shows(const ActivityBreakdown(clientMinutes: 200, transportMinutes: 40, trips: 1)), isFalse);
      expect(HomeDaySplit.shows(const ActivityBreakdown()), isFalse);
      expect(
        HomeDaySplit.shows(const ActivityBreakdown(internalMinutes: 90, projects: [ProjectMinutes(name: 'A', minutes: 90)])),
        isFalse,
        reason: 'one project is already on the project row',
      );
    });
  });

  testWidgets('no project: says so, and they can still switch', (tester) async {
    await _show(tester, Scaffold(body: HomeProjectRow(activity: null, onSwitch: () {})));

    expect(find.text('No project'), findsOneWidget);
    expect(find.byIcon(Icons.swap_horiz), findsOneWidget);
  });

  testWidgets('the day done: the last project, "Last project · until 12:41" and a chevron (Figma 1904:4)', (tester) async {
    var tapped = 0;
    await _show(
      tester,
      Scaffold(
        body: HomeProjectRow(
          activity: CurrentActivity(kind: ActivityKind.clientOnSite, since: _since, project: _roof),
          onSwitch: () => tapped++,
          until: '12:41',
        ),
      ),
    );

    expect(find.text('P-1071 Roof repairs'), findsOneWidget);
    expect(find.text('Last project · until 12:41'), findsOneWidget);
    expect(find.byType(PhoneChevron), findsOneWidget);
    expect(find.byIcon(Icons.swap_horiz), findsNothing, reason: 'nothing runs, so nothing to switch');
    await tester.tap(find.text('P-1071 Roof repairs'));
    expect(tapped, 1);
  });

  testWidgets('on no project the row says what they do and since when (Figma 1906:47)', (tester) async {
    await _show(tester, Scaffold(body: HomeProjectRow(activity: CurrentActivity(kind: ActivityKind.work, since: _since), onSwitch: () {})));

    final since = _since.toLocal();
    expect(find.text('No project'), findsOneWidget);
    expect(find.text('Work · since ${since.hour.toString().padLeft(2, '0')}:${since.minute.toString().padLeft(2, '0')}'), findsOneWidget);
  });

  group('Switch (Figma 1848:2)', () {
    Future<(_FakeActivityApi, ActivityController)> open(
      WidgetTester tester,
      MyActivity activity, {
      int? inside,
      Future<bool> Function()? startFirst,
    }) async {
      final api = _FakeActivityApi(activity);
      final controller = ActivityController(api, clock: () => _since.add(const Duration(hours: 2)));
      await controller.load();
      await _show(
        tester,
        Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => SwitchActivityScreen(controller: controller, placeNow: () async => inside, startFirst: startFirst),
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      return (api, controller);
    }

    testWidgets('the choices first: recent projects, Transport and the search; no button', (tester) async {
      await open(tester, _on(_towers));

      expect(find.text('What are you working on?'), findsOneWidget);
      expect(find.text('Your workday goes on.'), findsOneWidget);
      expect(find.text('Recent'), findsOneWidget);
      expect(find.text('P-1057 Cooling towers'), findsOneWidget);
      expect(find.text('Client site · Engis'), findsOneWidget);
      expect(find.text('Now'), findsOneWidget);
      expect(tester.widget<Text>(find.text('Now')).style!.color, JitanColors.ink, reason: 'brand colours only (Figma 1897:42)');
      expect(find.text('P-1071 Roof repairs'), findsNothing, reason: 'not used lately: found by searching');
      expect(find.text('Something else'), findsOneWidget);
      expect(find.text('Transport'), findsOneWidget);
      expect(find.text('Search all projects'), findsOneWidget);
      expect(find.byType(JitanMobileButton), findsNothing);
      expect(find.byType(PhoneChevron), findsOneWidget, reason: 'only the row that opens another page');
    });

    testWidgets('one tap on Transport switches, on the project they are on, and goes back', (tester) async {
      final (api, _) = await open(tester, _on(_towers));

      await tester.tap(find.text('Transport'));
      await tester.pumpAndSettle();

      expect(api.switches.single.kind, ActivityKind.transport);
      expect(api.switches.single.projectId, _towers.id);
      expect(api.switches.single.at, _since.add(const Duration(hours: 2)));
      expect(find.text('What are you working on?'), findsNothing, reason: 'back on the page it was opened from');
    });

    testWidgets('done with the project, not the day: "No project" switches to work on no project (Figma 1906:4)', (tester) async {
      final (api, _) = await open(tester, _on(_towers));

      expect(find.text('Done with this project · your day goes on'), findsOneWidget);
      await tester.tap(find.text('No project'));
      await tester.pumpAndSettle();

      expect((api.switches.single.kind, api.switches.single.projectId), (ActivityKind.work, null));
      expect(find.text('What are you working on?'), findsNothing, reason: 'back on Home; the day goes on');
    });

    testWidgets('on no project, or travelling, there is no "No project" to choose', (tester) async {
      await open(tester, _on(null, kind: ActivityKind.work));
      expect(find.text('Done with this project · your day goes on'), findsNothing);
    });

    testWidgets('the day done: a project starts the day again, then switches; nothing is Now (Figma 1904:4)', (tester) async {
      var started = 0;
      final (api, _) = await open(tester, _on(_towers), startFirst: () async {
        started++;
        return true;
      });

      expect(find.text('Now'), findsNothing, reason: 'nothing runs');
      expect(find.text('Transport'), findsNothing);
      expect(find.text('No project'), findsNothing);
      await tester.tap(find.text('P-1057 Cooling towers'));
      await tester.pumpAndSettle();

      expect(started, 1);
      expect((api.switches.single.kind, api.switches.single.projectId), (ActivityKind.clientOnSite, _towers.id));
      expect(find.text('What are you working on?'), findsNothing);
    });

    testWidgets('the day done: a start that was not saved switches nothing and says so', (tester) async {
      final (api, _) = await open(tester, _on(_towers), startFirst: () async => false);

      await tester.tap(find.text('P-1057 Cooling towers'));
      await tester.pumpAndSettle();

      expect(api.switches, isEmpty);
      expect(find.text('What are you working on?'), findsOneWidget);
      expect(find.byType(PhoneErrorNote), findsOneWidget);
    });

    testWidgets('a tap on what they are on already does nothing', (tester) async {
      final (api, _) = await open(tester, _on(_towers));

      await tester.tap(find.text('P-1057 Cooling towers'));
      await tester.pumpAndSettle();

      expect(api.switches, isEmpty);
      expect(find.text('What are you working on?'), findsOneWidget);
    });

    testWidgets('travelling: Transport is Now, and their project can be chosen again', (tester) async {
      final (api, _) = await open(tester, _on(_towers, kind: ActivityKind.transport));

      expect(tester.getTopLeft(find.text('Now')).dy, greaterThan(tester.getTopLeft(find.text('Something else')).dy));
      await tester.tap(find.text('P-1057 Cooling towers'));
      await tester.pumpAndSettle();

      expect((api.switches.single.kind, api.switches.single.projectId), (ActivityKind.clientOnSite, _towers.id));
    });

    testWidgets('while it is being saved the row says so and the others step back', (tester) async {
      final (api, _) = await open(tester, _on(null, kind: ActivityKind.work));
      api.wait = Completer<void>();

      await tester.tap(find.text('P-1057 Cooling towers'));
      await tester.pump();

      expect(find.text('Saving…'), findsOneWidget);
      final rows = tester.widgetList<SwitchRow>(find.byType(SwitchRow)).toList();
      expect([for (final row in rows) row.dimmed], [false, true, true]);
      expect(rows.every((row) => row.onTap == null), isTrue, reason: 'a second tap can’t switch twice');

      api.wait!.complete();
      await tester.pumpAndSettle();
      expect(find.text('What are you working on?'), findsNothing);
    });

    testWidgets('a switch that wasn’t saved says so and stays; the next tap tries again', (tester) async {
      final (api, _) = await open(tester, _on(_towers));
      api.fail = const ApiClientException.network('offline');

      await tester.tap(find.text('Transport'));
      await tester.pumpAndSettle();

      expect(find.text('The switch wasn’t saved'), findsOneWidget);
      expect(find.text('Check your connection and try again.'), findsOneWidget);
      expect(find.text('Saving…'), findsNothing);

      api.fail = null;
      await tester.tap(find.text('Transport'));
      await tester.pumpAndSettle();
      expect(api.switches.single.kind, ActivityKind.transport);
    });

    testWidgets('Search all projects: the typed letters find a project; a tap switches and goes back to the start', (tester) async {
      final (api, _) = await open(tester, _on(_towers));

      await tester.tap(find.text('Search all projects'));
      await tester.pumpAndSettle();
      expect(find.text('P-1071 Roof repairs'), findsOneWidget, reason: 'every project before anything is typed');
      expect(find.byType(PhoneChevron), findsNothing);

      await tester.enterText(find.byType(TextField), 'ROOF');
      await tester.pump();
      expect(find.text('P-1057 Cooling towers'), findsNothing);
      final title = tester.widget<RichText>(
        find.descendant(of: find.byType(SwitchRow), matching: find.byType(RichText)).first,
      );
      final parts = ((title.text as TextSpan).children!.single as TextSpan).children!.cast<TextSpan>();
      expect([for (final part in parts) part.text], ['P-1071 ', 'Roof', ' repairs']);
      expect(parts[1].style!.fontWeight, FontWeight.w600);

      await tester.enterText(find.byType(TextField), 'nothing like it');
      await tester.pump();
      expect(find.text('No projects match “nothing like it”.'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'p-1071');
      await tester.pump();
      await tester.tap(find.text('P-1071 Roof repairs'));
      await tester.pumpAndSettle();

      expect((api.switches.single.kind, api.switches.single.projectId), (ActivityKind.clientOnSite, _roof.id));
      expect(find.text('open'), findsOneWidget, reason: 'both pages closed');
      expect(find.text('Search all projects'), findsNothing);
    });

    testWidgets('no projects yet: the search says so', (tester) async {
      await open(
        tester,
        MyActivity(
          enabled: true,
          current: CurrentActivity(kind: ActivityKind.work, since: _since),
          projects: const [],
          companies: const [MyCompany(id: 7, name: 'Almeco', isDefault: true)],
        ),
      );

      expect(find.text('Recent'), findsNothing);
      await tester.tap(find.text('Search all projects'));
      await tester.pumpAndSettle();
      expect(find.text('No projects yet. HR adds them, and they appear here.'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
    });

    testWidgets('Switch and its search fit a small phone (320 × 568) without overflowing', (tester) async {
      await open(tester, _on(_towers));
      tester.view.physicalSize = const Size(320, 568);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Search all projects'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'p-1');
      await tester.pump();
      expect(tester.takeException(), isNull);
    });

    test('Jitan works out what a project means for the time', () {
      final projects = [_towers, _workshop, _roof];
      ActivityKind kind(MyProject project, {int? inside}) => SwitchKind.of(project, projects: projects, insideAddressId: inside);

      expect(kind(_workshop), ActivityKind.internal);
      expect(kind(_workshop, inside: 40), ActivityKind.internal);
      expect(kind(_towers), ActivityKind.clientOnSite, reason: 'the phone doesn’t know where it is');
      expect(kind(_towers, inside: _towers.id), ActivityKind.clientOnSite);
      expect(kind(_towers, inside: 40), ActivityKind.clientInHouse, reason: 'at one of our own workplaces');
      expect(kind(_towers, inside: _roof.id), ActivityKind.clientOnSite, reason: 'another client’s site is not ours');
    });

    testWidgets('a client project chosen at our own workplace is in-house', (tester) async {
      final (api, _) = await open(tester, _on(null, kind: ActivityKind.work), inside: 40);

      await tester.tap(find.text('P-1057 Cooling towers'));
      await tester.pumpAndSettle();

      expect(api.switches.single.kind, ActivityKind.clientInHouse);
    });
  });

  test('one kind of work alone is no breakdown', () {
    expect(const ActivityBreakdown(clientMinutes: 60).isMixed, isFalse);
    expect(const ActivityBreakdown(clientMinutes: 60, transportMinutes: 5).isMixed, isTrue);
  });
}
