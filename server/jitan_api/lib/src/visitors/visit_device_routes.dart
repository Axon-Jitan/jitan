import 'package:jitan_models/jitan_models.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';

import '../http/api_exception.dart';
import '../http/json_request.dart';
import '../http/json_response.dart';
import '../terminals/terminal_device_service.dart';
import '../terminals/terminal_repository.dart';
import 'visit_service.dart';

/// Visitors at the tablet (Figma `1757:2`). Consumer: the Jitan Terminal app.
/// No session and no permission: the tablet proves itself with its own
/// secret, as on the other `/terminal/` paths.
///
/// - `POST /terminal/visits` (`VisitCheckInRequest`): a visitor arrives.
/// - `POST /terminal/visits/find` (`VisitFindRequest`): the visitors still
///   inside who gave that phone number.
/// - `POST /terminal/visits/check-out` (`VisitCheckOutRequest`).
///
/// Every answer is `no-store`. [_visits] is `null` on a database without the
/// proposed `tblVisit` (GAP-10): these paths then answer 404.
class VisitDeviceRoutes {
  const VisitDeviceRoutes(this._terminals, this._visits);

  final TerminalDeviceService _terminals;
  final VisitService? _visits;

  Router get router => Router()
    ..post('/terminal/visits', _checkIn)
    ..post('/terminal/visits/find', _find)
    ..post('/terminal/visits/check-out', _checkOut);

  Future<Response> _checkIn(Request request) async {
    final terminal = await _terminal(request);
    return _answer((await _service.checkIn(terminal, await _read(request, VisitCheckInRequest.fromJson))).toJson());
  }

  Future<Response> _find(Request request) async {
    final terminal = await _terminal(request);
    return _answer((await _service.find(terminal, await _read(request, VisitFindRequest.fromJson))).toJson());
  }

  Future<Response> _checkOut(Request request) async {
    final terminal = await _terminal(request);
    return _answer((await _service.checkOut(terminal, await _read(request, VisitCheckOutRequest.fromJson))).toJson());
  }

  VisitService get _service => _visits ?? (throw const ApiException.notFound('Visitors are not available.'));

  Future<TerminalRow> _terminal(Request request) {
    final header = request.headers['authorization'];
    const scheme = 'bearer ';
    final token = header != null && header.toLowerCase().startsWith(scheme) ? header.substring(scheme.length).trim() : null;
    return _terminals.authenticate(token);
  }

  static Future<T> _read<T>(Request request, T Function(Map<String, Object?>) parse) async {
    try {
      return parse(await readJsonObject(request));
    } on FormatException catch (e) {
      throw ApiException.badRequest(e.message);
    }
  }

  static Response _answer(Map<String, Object?> body) => jsonResponse(body).change(headers: const {'cache-control': 'no-store'});
}
