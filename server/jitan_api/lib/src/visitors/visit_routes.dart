import 'package:jitan_models/jitan_models.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';

import '../auth/authorizer.dart';
import '../auth/permission.dart';
import '../auth/request_identity.dart';
import '../http/api_exception.dart';
import '../http/json_response.dart';
import '../http/path_id.dart';
import 'visit_service.dart';

/// Visitors for HR. Consumer: the HR/Admin Visitors page (Figma `1758:2`,
/// `1758:252`). A visitor belongs to no company, like the terminal they check
/// in at, so these paths have none: the permission is checked without one.
///
/// - `GET /features`: what this installation offers (`ServerFeatures`), so
///   the website lists Visitors only where they work. Any signed-in person;
///   it says nothing about anyone, so no permission.
/// - `GET /visitors?from=…&to=…` (`VisitListResponse`): who is inside and the
///   visits of the period; `no-store`, it holds phone numbers.
/// - `GET /visitors/{id}/photo` (`VisitPhotoResponse`): their face, while it
///   is kept (a week); `no-store`.
/// - `DELETE /visitors/{id}/photo` (`Visit`): removes it at the visitor's
///   request, before the week is out; audited.
/// - `POST /visitors/{id}/check-out`: for a visitor who left without it.
///
/// [_visits] is `null` on a database without the proposed `tblVisit`
/// (GAP-10): the visitor paths then answer 404. [_birthdays]: the server
/// has the proposed birthday columns (GAP-17).
class VisitRoutes {
  const VisitRoutes(this._authorizer, this._visits, {this._birthdays = false});

  final Authorizer _authorizer;
  final VisitService? _visits;
  final bool _birthdays;

  Router get router => Router()
    ..get('/features', _features)
    ..get('/visitors', _list)
    ..get('/visitors/<visitId|[0-9]+>/photo', _photo)
    ..delete('/visitors/<visitId|[0-9]+>/photo', _removePhoto)
    ..post('/visitors/<visitId|[0-9]+>/check-out', _checkOut);

  Future<Response> _features(Request request) async {
    request.identity;
    return jsonResponse(ServerFeatures(visitors: _visits != null, birthdays: _birthdays).toJson());
  }

  Future<Response> _list(Request request) async {
    await _authorizer.require(request, Permission.viewVisitors);
    final query = request.url.queryParameters;
    return _answer((await _service.list(from: query['from'], to: query['to'])).toJson());
  }

  Future<Response> _photo(Request request, String visitId) async {
    await _authorizer.require(request, Permission.viewVisitors);
    return _answer((await _service.photo(pathId(visitId, 'No such visit.'))).toJson());
  }

  Future<Response> _removePhoto(Request request, String visitId) async {
    final identity = await _authorizer.require(request, Permission.manageVisitors);
    return _answer((await _service.removePhoto(identity.userId, pathId(visitId, 'No such visit.'))).toJson());
  }

  Future<Response> _checkOut(Request request, String visitId) async {
    final identity = await _authorizer.require(request, Permission.manageVisitors);
    return _answer((await _service.checkOutByHr(identity.userId, pathId(visitId, 'No such visit.'))).toJson());
  }

  VisitService get _service => _visits ?? (throw const ApiException.notFound('Visitors are not available.'));

  static Response _answer(Map<String, Object?> body) => jsonResponse(body).change(headers: const {'cache-control': 'no-store'});
}
