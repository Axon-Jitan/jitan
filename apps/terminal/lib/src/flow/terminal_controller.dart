import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:jitan_api_client/jitan_api_client.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:logging/logging.dart';

import '../device/terminal_store.dart';
import 'terminal_view.dart';

final _log = Logger('terminal');

/// The tablet's whole flow, and no rules: the server decides whether a scan
/// checks in or out (D41), and nothing is kept for later (D42). QR values are
/// credentials: never logged.
class TerminalController extends ChangeNotifier {
  TerminalController({
    required this._api,
    required this._store,
    required this._setToken,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final TerminalDeviceApi _api;
  final TerminalStore _store;

  /// Gives the API its secret; `null` once it is no longer valid.
  final ValueChanged<String?> _setToken;
  final DateTime Function() _clock;

  /// How long a result stays before the camera is back.
  static const resultFor = Duration(seconds: 5);

  /// Checking in stays longer: time to change the project (product owner,
  /// 2026-12-18). A touch stops it ([hold]).
  static const checkedInFor = Duration(seconds: 10);

  /// A changed project stays this long: time to see it and to tap Undo.
  static const projectResultFor = Duration(seconds: 10);

  /// A screen that waits for a choice goes back to the camera after this
  /// long untouched, so a shared tablet isn't left on someone's name.
  static const choiceIdleFor = Duration(seconds: 30);
  static const hrNoteFor = Duration(seconds: 8);
  static const readyFor = Duration(seconds: 3);
  static const noteFor = Duration(seconds: 4);

  /// The search goes back to the camera after this long with nothing typed,
  /// so a shared tablet isn't left on someone's name.
  static const searchIdleFor = Duration(seconds: 30);

  /// A visitor's screens go back to the camera after this long untouched.
  static const visitorIdleFor = Duration(seconds: 60);

  /// A search starts when the typing pauses.
  static const searchAfter = Duration(milliseconds: 300);

  /// How often HR hears this tablet is alive.
  static const checkInEvery = Duration(minutes: 1);

  /// A code still in front of the camera isn't a new scan.
  static const sameCodeFor = Duration(seconds: 8);

  TerminalView _view = const Starting();
  TerminalView get view => _view;

  TerminalInfo? _terminal;
  TerminalInfo? get terminal => _terminal;

  Timer? _back;
  Timer? _checkIn;
  Timer? _search;
  int _searchRun = 0;
  bool _busy = false;
  bool _disposed = false;
  String? _lastCode;
  DateTime? _lastCodeAt;

  bool get busy => _busy;

  Future<void> start() async {
    final token = await _store.token();
    if (token == null) return _show(const Connecting());
    _setToken(token);
    await _checkInNow();
    if (_view is Starting) _show(const Scanning());
    _startCheckIns();
  }

  void _startCheckIns() {
    _checkIn?.cancel();
    _checkIn = Timer.periodic(checkInEvery, (_) => _checkInNow());
  }

  Future<void> _checkInNow() async {
    try {
      _terminal = await _api.me();
      _notify();
    } on ApiClientException catch (e) {
      if (e.statusCode == 401) return _disconnected();
      _log.warning('The check-in failed: ${e.kind.name} ${e.statusCode ?? ''}');
    }
  }

  /// HR removed or reconnected this terminal.
  Future<void> _disconnected() async {
    _checkIn?.cancel();
    _back?.cancel();
    _terminal = null;
    _setToken(null);
    await _store.clearToken();
    _show(const Connecting());
  }

  /// Whatever the camera read on the current screen.
  Future<void> scanned(String code) async {
    if (_busy || _isRepeat(code)) return;
    _lastCode = code;
    _lastCodeAt = _clock();
    if (_view is Connecting) return _pair(code);
    if (_view is Scanning && (_terminal?.canScan ?? true)) return _scan(code);
  }

  bool _isRepeat(String code) {
    final at = _lastCodeAt;
    return code == _lastCode && at != null && _clock().difference(at) < sameCodeFor;
  }

  Future<void> _pair(String code) async {
    _setBusy(true);
    try {
      final paired = await _api.pair(
        TerminalPairRequest(qrCode: code, deviceId: await _store.deviceId(), deviceName: await _store.deviceName()),
      );
      await _store.saveToken(paired.token);
      _setToken(paired.token);
      _terminal = paired.terminal;
      _startCheckIns();
      _show(TabletReady(paired.terminal));
      _returnIn(readyFor);
    } on ApiClientException catch (e) {
      _show(Connecting(problem: _connectProblem(e)));
    } finally {
      _setBusy(false);
    }
  }

  static ConnectProblem _connectProblem(ApiClientException e) {
    if (e.kind == ApiFailureKind.network) return ConnectProblem.noConnection;
    return switch (e.error?.code) {
      ApiErrorCode.qrExpired || ApiErrorCode.qrAlreadyUsed => ConnectProblem.expired,
      _ => ConnectProblem.unreadable,
    };
  }

  Future<void> _scan(String code) async {
    _setBusy(true);
    try {
      final request = TerminalScanRequest(qrCode: code, at: _clock().toUtc());
      final result = await _sendScan(request);
      if (result.outcome == TerminalScanOutcome.checkOutOrProject) {
        _show(CheckOutOrProject(result, request));
        _returnIn(choiceIdleFor);
        return;
      }
      _show(Registered(result, code));
      _returnIn(result.outcome == TerminalScanOutcome.checkedIn ? checkedInFor : resultFor);
    } on ApiClientException catch (e) {
      await _refused(e);
    } finally {
      _setBusy(false);
    }
  }

  /// Sends [request]; when its answer is lost, sends the very same scan
  /// once more. It carries the same time, so a scan the server already has
  /// comes back as already registered, never as a second check-in or a
  /// check-out (review M11, product owner 2026-11-16).
  Future<TerminalScanResult> _sendScan(TerminalScanRequest request) async {
    try {
      return await _api.scan(request);
    } on ApiClientException catch (e) {
      if (!_answerLost(e)) rethrow;
      _log.info('No answer to a scan; sending it once more.');
      return _api.scan(request);
    }
  }

  /// No answer, or the server failed: the scan may or may not be stored.
  static bool _answerLost(ApiClientException e) => e.kind == ApiFailureKind.network || (e.statusCode ?? 0) >= 500;

  Future<void> _refused(ApiClientException e) async {
    if (e.statusCode == 401) return _disconnected();
    switch (e.error?.code) {
      case ApiErrorCode.qrNotRecognised || ApiErrorCode.validationFailed || ApiErrorCode.badRequest:
        _show(const Scanning(unreadable: true));
        _returnIn(noteFor);
      case ApiErrorCode.employeeUnavailable || ApiErrorCode.scanNotAllowed:
        _show(const SeeHr());
        _returnIn(hrNoteFor);
      case ApiErrorCode.outsideWorkingHours:
        _show(const SeeHr(outsideHours: true));
        _returnIn(hrNoteFor);
      case ApiErrorCode.terminalOff:
        await _checkInNow();
        _show(const Scanning());
      default:
        _log.warning('A scan failed: ${e.kind.name} ${e.statusCode ?? ''}');
        _show(const NoConnection());
    }
  }

  /// A touch on the check-in: the countdown stops, so there is time to tap
  /// Change; untouched for a while, the camera still comes back.
  void hold() {
    final view = _view;
    if (view is! Registered || view.held) return;
    _show(Registered(view.result, view.qrCode, held: true));
    _returnIn(choiceIdleFor);
  }

  /// "Change" after checking in, or "Change project" when asked: their
  /// projects, until they choose or leave it.
  void chooseProject() {
    final (result, qrCode) = switch (_view) {
      Registered(:final result, :final qrCode) => (result, qrCode),
      CheckOutOrProject(:final result, :final scan) => (result, scan.qrCode),
      _ => (null, null),
    };
    if (result == null || qrCode == null) return;
    _show(ChoosingProject(result, qrCode));
    _returnIn(choiceIdleFor);
  }

  /// "Check out" when asked: the same scan again, which now ends the day at
  /// the moment it was made.
  Future<void> checkOut() async {
    final view = _view;
    if (view is! CheckOutOrProject || _busy) return;
    _back?.cancel();
    _setBusy(true);
    try {
      final scan = view.scan;
      final result = await _sendScan(TerminalScanRequest(qrCode: scan.qrCode, at: scan.at, checkOut: true));
      _show(Registered(result, scan.qrCode));
      _returnIn(resultFor);
    } on ApiClientException catch (e) {
      await _refused(e);
    } finally {
      _setBusy(false);
    }
  }

  /// "Search all projects": every active project, the first of them at once.
  void anotherProject() {
    final view = _view;
    if (view is! ChoosingProject) return;
    _show(FindingProject(view.result, view.qrCode));
    _returnIn(searchIdleFor);
    unawaited(_find(''));
  }

  /// Each letter typed; the search itself waits for a pause.
  void searchProjects(String text) {
    if (_view is! FindingProject) return;
    _returnIn(searchIdleFor);
    _search?.cancel();
    _search = Timer(searchAfter, () => unawaited(_find(text)));
  }

  Future<void> _find(String text) async {
    final view = _view;
    if (view is! FindingProject) return;
    final run = ++_searchRun;
    // An answer that comes after a newer search, or after leaving, is dropped.
    bool current() => run == _searchRun && _view is FindingProject;
    try {
      final found = await _api.projects(
        TerminalProjectsRequest(qrCode: view.qrCode, at: _clock().toUtc(), search: text.trim()),
      );
      if (current()) _show(FindingProject(view.result, view.qrCode, matches: found.projects));
    } on ApiClientException catch (e) {
      if (e.statusCode == 401) return await _disconnected();
      if (current()) _show(FindingProject(view.result, view.qrCode, matches: const [], failed: true));
    }
  }

  /// Back from the search to their own projects.
  void backToChoices() {
    final view = _view;
    if (view is! FindingProject) return;
    _back?.cancel();
    _search?.cancel();
    _show(ChoosingProject(view.result, view.qrCode));
    _returnIn(choiceIdleFor);
  }

  /// "Stop working on it": still checked in, on no project.
  Future<void> stopProject() async {
    final view = _view;
    final name = view is ChoosingProject ? view.result.current?.project?.name : null;
    if (name == null) return;
    await switchTo(ActivityKind.work, stopping: name);
  }

  Future<void> switchTo(ActivityKind kind, {int? projectId, String? stopping}) async {
    final (result, qrCode) = switch (_view) {
      ChoosingProject(:final result, :final qrCode) || FindingProject(:final result, :final qrCode) => (result, qrCode),
      _ => (null, null),
    };
    if (result == null || qrCode == null) return;
    _back?.cancel();
    _search?.cancel();
    _setBusy(true);
    try {
      final at = _clock().toUtc();
      final changed = await _api.switchTo(TerminalSwitchRequest(qrCode: qrCode, kind: kind, at: at, projectId: projectId));
      // Says what they are on now, then the camera is back.
      final made = (qrCode: qrCode, at: at, before: result);
      _show(stopping == null ? ProjectChanged(changed, made) : ProjectStopped(changed, stopping, made));
      _returnIn(projectResultFor);
    } on ApiClientException catch (e) {
      if (e.statusCode == 401) return await _disconnected();
      _show(ChoosingProject(result, qrCode, failed: true));
      _returnIn(choiceIdleFor);
    } finally {
      _setBusy(false);
    }
  }

  /// Undo on the result: the switch just made is taken back, and the
  /// question is there again with what they are on, so a mis-tap is put
  /// right without another scan.
  Future<void> undoSwitch() async {
    final view = _view;
    final made = switch (view) {
      ProjectChanged(:final made) || ProjectStopped(:final made) => made,
      _ => null,
    };
    if (made == null || _busy) return;
    _back?.cancel();
    _setBusy(true);
    try {
      final now = await _api.undoSwitch(TerminalUndoRequest(qrCode: made.qrCode, at: made.at));
      final before = made.before;
      _show(
        ChoosingProject(
          // On nothing again: checked in since when they were, not since now.
          TerminalScanResult(
            outcome: before.outcome,
            timeLocal: before.timeLocal,
            firstName: now.firstName ?? before.firstName,
            current: now.current,
            projects: now.projects,
            canChoose: now.canChoose,
          ),
          made.qrCode,
        ),
      );
      _returnIn(choiceIdleFor);
    } on ApiClientException catch (e) {
      if (e.statusCode == 401) return await _disconnected();
      _show(switch (view) {
        ProjectChanged(:final result) => ProjectChanged(result, made, undoFailed: true),
        ProjectStopped(:final result, :final projectName) => ProjectStopped(result, projectName, made, undoFailed: true),
        _ => view,
      });
      _returnIn(projectResultFor);
    } finally {
      _setBusy(false);
    }
  }

  /// Whether visitors check in here: a terminal that is switched on,
  /// on a server that has visitors.
  bool get offersVisitors => (_terminal?.visitors ?? false) && (_terminal?.canScan ?? false);

  /// "I'm a visitor", on the camera screen.
  void visitor() {
    if (_view is! Scanning || !offersVisitors) return;
    _show(const VisitorWelcome());
    _returnIn(visitorIdleFor);
  }

  void visitorArriving() {
    if (_view is! VisitorWelcome) return;
    _show(const VisitorArriving());
    _returnIn(visitorIdleFor);
  }

  void visitorLeaving() {
    if (_view is! VisitorWelcome) return;
    _show(const VisitorLeaving());
    _returnIn(visitorIdleFor);
  }

  /// Back to "arriving or leaving?".
  void visitorBack() {
    if (_view is! VisitorArriving && _view is! VisitorLeaving) return;
    _search?.cancel();
    _show(const VisitorWelcome());
    _returnIn(visitorIdleFor);
  }

  /// A visitor is still typing: the screen stays.
  void visitorTouched() {
    if (_view is VisitorArriving || _view is VisitorLeaving) _returnIn(visitorIdleFor);
  }

  /// Sends the visitor's details as typed, and their photo unless they
  /// skipped it; the server checks them. The photo is not kept here.
  Future<void> visitorCheckIn({
    required String name,
    required String phone,
    required String host,
    String? company,
    String? plate,
    Uint8List? photo,
  }) async {
    if (_view is! VisitorArriving || _busy) return;
    _back?.cancel();
    _setBusy(true);
    final request = VisitCheckInRequest(
      name: name,
      phone: phone,
      host: host,
      company: company,
      plate: plate,
      photo: photo == null ? null : base64Encode(photo),
      at: _clock().toUtc(),
    );
    try {
      final visit = await _sendOnceMore(() => _api.visitorIn(request));
      _show(VisitorCheckedIn(visit));
      _returnIn(resultFor);
    } on ApiClientException catch (e) {
      if (e.statusCode == 401) return await _disconnected();
      final field = e.error?.field;
      _show(VisitorArriving(problemField: field, failed: field == null));
      _returnIn(visitorIdleFor);
    } finally {
      _setBusy(false);
    }
  }

  /// Each digit typed; a whole phone number is looked up when the typing
  /// pauses, and anything less finds nothing.
  void visitorPhone(String phone) {
    if (_view is! VisitorLeaving) return;
    _returnIn(visitorIdleFor);
    _search?.cancel();
    ++_searchRun;
    if (!VisitRules.isPhone(phone.trim())) return _show(const VisitorLeaving());
    _search = Timer(searchAfter, () => unawaited(_findVisit(phone)));
  }

  Future<void> _findVisit(String phone) async {
    if (_view is! VisitorLeaving) return;
    final run = ++_searchRun;
    bool current() => run == _searchRun && _view is VisitorLeaving;
    try {
      final found = await _api.visitorFind(VisitFindRequest(phone: phone));
      if (current()) _show(VisitorLeaving(matches: found.visits));
    } on ApiClientException catch (e) {
      if (e.statusCode == 401) return await _disconnected();
      if (current()) _show(const VisitorLeaving(matches: [], failed: true));
    }
  }

  Future<void> visitorCheckOut(TabletVisit visit, String phone) async {
    final view = _view;
    if (view is! VisitorLeaving || _busy) return;
    _back?.cancel();
    _search?.cancel();
    _setBusy(true);
    final request = VisitCheckOutRequest(visitId: visit.id, phone: phone, at: _clock().toUtc());
    try {
      final left = await _sendOnceMore(() => _api.visitorOut(request));
      _show(VisitorCheckedOut(left));
      _returnIn(resultFor);
    } on ApiClientException catch (e) {
      if (e.statusCode == 401) return await _disconnected();
      _show(VisitorLeaving(matches: view.matches ?? const [], failed: true));
      _returnIn(visitorIdleFor);
    } finally {
      _setBusy(false);
    }
  }

  /// Sends once more when the answer was lost. The server takes the same
  /// visitor twice as one visit, and a second check-out changes nothing.
  Future<T> _sendOnceMore<T>(Future<T> Function() send) async {
    try {
      return await send();
    } on ApiClientException catch (e) {
      if (!_answerLost(e)) rethrow;
      return send();
    }
  }

  /// Back to the camera, now.
  void backToCamera() {
    _back?.cancel();
    _search?.cancel();
    _show(const Scanning());
  }

  void _returnIn(Duration after) {
    _back?.cancel();
    _back = Timer(after, backToCamera);
  }

  void _setBusy(bool busy) {
    _busy = busy;
    _notify();
  }

  void _show(TerminalView view) {
    _view = view;
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _back?.cancel();
    _search?.cancel();
    _checkIn?.cancel();
    super.dispose();
  }
}
