import 'package:jitan_models/jitan_models.dart';

import 'api_client_exception.dart';
import 'api_transport.dart';

/// What the Jitan Terminal tablet itself calls. The transport's access token
/// is the tablet's own secret, not a person's session.
class TerminalDeviceApi {
  const TerminalDeviceApi(this._transport);

  final ApiTransport _transport;

  Future<TerminalPairResponse> pair(TerminalPairRequest request) async {
    final json = await _transport.postJson('terminal/pair', request.toJson());
    try {
      return TerminalPairResponse.fromJson(json);
    } on FormatException catch (e) {
      throw ApiClientException.invalidResponse(200, 'Pairing: ${e.message}');
    }
  }

  /// The regular check-in: says what this tablet is and whether it can scan.
  Future<TerminalInfo> me() async {
    final json = await _transport.getJson('terminal/me');
    try {
      return TerminalInfo.fromJson(json);
    } on FormatException catch (e) {
      throw ApiClientException.invalidResponse(200, 'Terminal: ${e.message}');
    }
  }

  Future<TerminalScanResult> scan(TerminalScanRequest request) async =>
      _result(await _transport.postJson('terminal/scan', request.toJson()));

  Future<TerminalScanResult> switchTo(TerminalSwitchRequest request) async =>
      _result(await _transport.postJson('terminal/switch', request.toJson()));

  /// Undo, right after a switch made by mistake: what they are on again.
  Future<TerminalScanResult> undoSwitch(TerminalUndoRequest request) async =>
      _result(await _transport.postJson('terminal/switch/undo', request.toJson()));

  /// "Another project": the active projects that match [request]'s search.
  Future<TerminalProjectList> projects(TerminalProjectsRequest request) async {
    final json = await _transport.postJson('terminal/projects', request.toJson());
    try {
      return TerminalProjectList.fromJson(json);
    } on FormatException catch (e) {
      throw ApiClientException.invalidResponse(200, 'Projects: ${e.message}');
    }
  }

  /// A visitor arrives.
  Future<TabletVisit> visitorIn(VisitCheckInRequest request) async =>
      _visit(await _transport.postJson('terminal/visits', request.toJson()));

  /// The visitors still inside who gave that phone number.
  Future<TabletVisitList> visitorFind(VisitFindRequest request) async {
    final json = await _transport.postJson('terminal/visits/find', request.toJson());
    try {
      return TabletVisitList.fromJson(json);
    } on FormatException catch (e) {
      throw ApiClientException.invalidResponse(200, 'Visits: ${e.message}');
    }
  }

  /// A visitor leaves.
  Future<TabletVisit> visitorOut(VisitCheckOutRequest request) async =>
      _visit(await _transport.postJson('terminal/visits/check-out', request.toJson()));

  static TabletVisit _visit(Map<String, Object?> json) {
    try {
      return TabletVisit.fromJson(json);
    } on FormatException catch (e) {
      throw ApiClientException.invalidResponse(200, 'Visit: ${e.message}');
    }
  }

  static TerminalScanResult _result(Map<String, Object?> json) {
    try {
      return TerminalScanResult.fromJson(json);
    } on FormatException catch (e) {
      throw ApiClientException.invalidResponse(200, 'Scan: ${e.message}');
    }
  }
}
