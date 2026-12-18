import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:jitan_api_client/jitan_api_client.dart';
import 'package:jitan_core/jitan_core.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:terminal/src/app/terminal_app.dart';
import 'package:terminal/src/device/terminal_store.dart';
import 'package:terminal/src/flow/terminal_controller.dart';

const info = TerminalInfo(id: 1, name: 'Almeco Reception', canScan: true);

const reception = TerminalInfo(id: 1, name: 'Almeco Reception', canScan: true, visitors: true);
const sarah = TabletVisit(id: 7, name: 'Sarah Johnson', host: 'Kevin De Vos', timeLocal: '09:48');

const towers = MyProject(id: 1, name: 'Cooling towers', isClient: true, placeName: 'Engis');
const workshop = MyProject(id: 2, name: 'Clean the workshop', isClient: false, placeName: 'Almeco');

TerminalScanResult scanResult(
  TerminalScanOutcome outcome, {
  MyProject? project = towers,
  String? name = 'Disan',
  List<MyProject> projects = const [towers, workshop],
}) => TerminalScanResult(
  outcome: outcome,
  timeLocal: '09:42',
  firstName: name,
  current: project == null
      ? null
      : CurrentActivity(kind: ActivityKind.clientOnSite, since: DateTime.utc(2026, 11, 2, 8), project: project),
  projects: projects,
  canChoose: true,
);

ApiClientException refused(int status, String code) =>
    ApiClientException.server(status, ApiError(code: code, message: 'x'));

class FakeStore implements TerminalStore {
  FakeStore({this.saved});

  String? saved;

  @override
  Future<String?> token() async => saved;

  @override
  Future<void> saveToken(String token) async => saved = token;

  @override
  Future<void> clearToken() async => saved = null;

  @override
  Future<String> deviceId() async => 'tablet-1';

  @override
  Future<String?> deviceName() async => 'Samsung Tab A9';
}

class FakeDeviceApi implements TerminalDeviceApi {
  TerminalInfo info_ = info;
  TerminalScanResult result = scanResult(TerminalScanOutcome.checkedIn);
  ApiClientException? failMe;
  ApiClientException? failScan;
  ApiClientException? failPair;
  ApiClientException? failSwitch;
  final scans = <TerminalScanRequest>[];
  final switches = <TerminalSwitchRequest>[];
  final pairs = <TerminalPairRequest>[];
  final searches = <TerminalProjectsRequest>[];
  List<MyProject> found = const [towers, workshop];
  ApiClientException? failProjects;

  /// What a switch answers; the scan's answer when not set.
  TerminalScanResult? switched;

  /// A switch waits for this before it answers.
  Completer<void>? holdSwitch;

  @override
  Future<TerminalInfo> me() async {
    if (failMe case final failure?) throw failure;
    return info_;
  }

  @override
  Future<TerminalPairResponse> pair(TerminalPairRequest request) async {
    pairs.add(request);
    if (failPair case final failure?) throw failure;
    return TerminalPairResponse(token: '1.secret', terminal: info_);
  }

  @override
  Future<TerminalScanResult> scan(TerminalScanRequest request) async {
    scans.add(request);
    if (failScan case final failure?) throw failure;
    if (loseScanAnswers > 0) {
      loseScanAnswers--;
      throw const ApiClientException.network('answer lost');
    }
    return result;
  }

  /// The next scans whose answer is lost on the way back.
  int loseScanAnswers = 0;

  @override
  Future<TerminalScanResult> switchTo(TerminalSwitchRequest request) async {
    switches.add(request);
    if (holdSwitch case final hold?) await hold.future;
    if (failSwitch case final failure?) throw failure;
    return switched ?? result;
  }

  final undos = <TerminalUndoRequest>[];
  ApiClientException? failUndo;

  /// What an undo answers; the scan's answer when not set.
  TerminalScanResult? undone;

  @override
  Future<TerminalScanResult> undoSwitch(TerminalUndoRequest request) async {
    undos.add(request);
    if (failUndo case final failure?) throw failure;
    return undone ?? result;
  }

  final visitorsIn = <VisitCheckInRequest>[];
  final visitorFinds = <VisitFindRequest>[];
  final visitorsOut = <VisitCheckOutRequest>[];
  List<TabletVisit> openVisits = const [sarah];
  ApiClientException? failVisitorIn;

  /// The next visitor check-ins whose answer is lost on the way back.
  int loseVisitorAnswers = 0;

  @override
  Future<TabletVisit> visitorIn(VisitCheckInRequest request) async {
    visitorsIn.add(request);
    if (failVisitorIn case final failure?) throw failure;
    if (loseVisitorAnswers > 0) {
      loseVisitorAnswers--;
      throw const ApiClientException.network('answer lost');
    }
    return TabletVisit(id: 7, name: request.name, host: request.host, timeLocal: '09:48');
  }

  @override
  Future<TabletVisitList> visitorFind(VisitFindRequest request) async {
    visitorFinds.add(request);
    return TabletVisitList(visits: openVisits);
  }

  @override
  Future<TabletVisit> visitorOut(VisitCheckOutRequest request) async {
    visitorsOut.add(request);
    return const TabletVisit(id: 7, name: 'Sarah Johnson', host: 'Kevin De Vos', timeLocal: '11:20');
  }

  @override
  Future<TerminalProjectList> projects(TerminalProjectsRequest request) async {
    searches.add(request);
    if (failProjects case final failure?) throw failure;
    return TerminalProjectList(projects: found);
  }
}

class FakeLanguagesApi implements LanguagesApi {
  @override
  Future<List<Language>> listLanguages() async => const [];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// The app with a camera a test can read codes through.
class Harness {
  Harness({String? token}) : store = FakeStore(saved: token);

  final api = FakeDeviceApi();
  final FakeStore store;
  DateTime now = DateTime(2026, 11, 2, 9, 42);
  String? token;
  ValueChanged<String>? read;

  /// What the visitor's camera takes: a tiny JPEG, or `null` when it can't.
  Uint8List? photo = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, 1, 2, 3]);

  late final controller = TerminalController(api: api, store: store, setToken: (value) => token = value, clock: () => now);

  Widget app() {
    final languages = FakeLanguagesApi();
    return TerminalApp(
      controller: controller,
      languagesApi: languages,
      translations: TranslationService(languages),
      clock: () => now,
      camera: (onRead) {
        read = onRead;
        return const SizedBox.expand();
      },
      faceCamera: (shutter) {
        shutter.attach(() async => photo);
        return const SizedBox.expand();
      },
    );
  }
}
