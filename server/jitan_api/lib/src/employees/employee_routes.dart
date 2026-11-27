import 'package:jitan_models/jitan_models.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';

import '../auth/authorizer.dart';
import '../auth/permission.dart';
import '../auth/request_identity.dart';
import '../http/api_exception.dart';
import '../http/path_id.dart';
import '../http/json_request.dart';
import '../http/json_response.dart';
import 'employee_import_service.dart';
import 'employee_service.dart';

/// HTTP endpoints for a company's employees. Consumer: the HR/Admin
/// Employees screen (`apps/admin_web`).
///
/// - `GET /companies/{companyId}/employees?search=<text>`
/// - `GET /employees?search=<text>`: the employees of every company the
///   viewer may see (no "Current company" chosen), each once
/// - `POST /companies/{companyId}/employees` with a `CreateEmployeeRequest`
/// - `POST /companies/{companyId}/employees/import/check` with an
///   `EmployeeImportRequest`: the rows that can't be imported (Import
///   employees preview)
/// - `POST /companies/{companyId}/employees/import` with the same body: adds
///   the ready rows, skips the others
/// - `GET /companies/{companyId}/employees/{userId}`
/// - `POST /companies/{companyId}/employees/{userId}/onboarding-qr`: a new
///   temporary onboarding QR (replaces the previous one)
/// - `POST /companies/{companyId}/employees/{userId}/remove`: "Remove
///   employee" (hidden everywhere, kept in the database as MFD)
/// - `POST /companies/{companyId}/employees/{userId}/reset-access`: "Reset
///   account access" (clears the password, ends every session)
/// - `POST /companies/{companyId}/employees/{userId}/recovery-qr`: a new
///   temporary recovery QR, after a reset
class EmployeeRoutes {
  const EmployeeRoutes(this._authorizer, this._employees, this._import);

  final Authorizer _authorizer;
  final EmployeeService _employees;
  final EmployeeImportService _import;

  static const _path = '/companies/<companyId|[0-9]+>/employees';
  static const _employeePath = '$_path/<userId|[0-9]+>';

  Router get router => Router()
    ..get(_path, _list)
    ..get('/employees', _listAll)
    ..post(_path, _create)
    ..post('/employees', _createUnassigned)
    ..post('$_employeePath/link', _linkFirstCompany)
    ..post('$_path/import/check', _checkImport)
    ..post('$_path/import', _runImport)
    ..get(_employeePath, _details)
    ..post('$_employeePath/onboarding-qr', (Request r, String c, String u) => _temporaryQr(r, c, u, TemporaryQrPurpose.onboarding))
    ..post('$_employeePath/recovery-qr', (Request r, String c, String u) => _temporaryQr(r, c, u, TemporaryQrPurpose.recovery))
    ..post('$_employeePath/reset-access', _resetAccess)
    ..post('$_employeePath/deactivate', (Request r, String c, String u) => _setActive(r, c, u, active: false))
    ..post('$_employeePath/reactivate', (Request r, String c, String u) => _setActive(r, c, u, active: true));

  Future<Response> _setActive(Request request, String companyId, String userId, {required bool active}) async {
    final id = _companyId(companyId);
    final identity = await _authorizer.require(request, Permission.changeEmployeeStatus, companyId: id);
    await _employees.setActive(
      identity.userId,
      id,
      _id(userId),
      active: active,
      mayManage: (other) => _authorizer.require(request, Permission.changeEmployeeStatus, companyId: other),
    );
    return Response(204);
  }

  Future<Response> _resetAccess(Request request, String companyId, String userId) async {
    final id = _companyId(companyId);
    final identity = await _authorizer.require(request, Permission.resetEmployeeAccess, companyId: id);
    await _employees.resetAccess(
      identity.userId,
      id,
      _id(userId),
      mayManage: (other) => _authorizer.require(request, Permission.resetEmployeeAccess, companyId: other),
    );
    return Response(204);
  }

  Future<Response> _temporaryQr(Request request, String companyId, String userId, TemporaryQrPurpose purpose) async {
    final id = _companyId(companyId);
    final identity = await _authorizer.require(request, Permission.issueTemporaryQr, companyId: id);
    final qr = await _employees.temporaryQr(identity.userId, id, _id(userId), purpose);
    // The value is a credential: keep it out of every cache.
    return jsonResponse(qr.toJson()).change(headers: const {'cache-control': 'no-store'});
  }

  Future<Response> _details(Request request, String companyId, String userId) async {
    final id = _companyId(companyId);
    await _authorizer.require(request, Permission.viewEmployees, companyId: id);
    final employee = _id(userId);
    return jsonResponse((await _employees.details(id, employee)).toJson());
  }

  Future<Response> _list(Request request, String companyId) async {
    final id = _companyId(companyId);
    await _authorizer.require(request, Permission.viewEmployees, companyId: id);
    final employees = await _employees.listForCompany(id, search: request.url.queryParameters['search']);
    return jsonResponse(EmployeeListResponse(companyId: id, employees: employees).toJson());
  }

  /// Every company is checked on its own: only those where the viewer has
  /// `viewEmployees` are listed (ENGINEERING_RULES §28a.5).
  Future<Response> _listAll(Request request) async {
    // 401 without an identity, even when there is no company to check.
    request.identity;
    final employees = await _employees.listForAllCompanies(
      search: request.url.queryParameters['search'],
      mayView: (companyId) => _authorizer.may(request, Permission.viewEmployees, companyId: companyId),
      includeUnassigned: await _authorizer.may(request, Permission.viewEmployees),
    );
    return jsonResponse(EmployeeListResponse(companyId: null, employees: employees).toJson());
  }

  Future<Response> _create(Request request, String companyId) async {
    final id = _companyId(companyId);
    final identity = await _authorizer.require(request, Permission.createEmployee, companyId: id);
    final CreateEmployeeRequest body;
    try {
      body = CreateEmployeeRequest.fromJson(await readJsonObject(request));
    } on FormatException catch (e) {
      throw ApiException.badRequest(e.message);
    }
    // Adding the employee to other companies needs the right there too.
    for (final other in body.companyIds) {
      if (other != id) {
        await _authorizer.require(request, Permission.createEmployee, companyId: other);
      }
    }
    final created = await _employees.create(identity.userId, id, body);
    return jsonResponse(created.toJson(), statusCode: 201);
  }

  Future<Response> _createUnassigned(Request request) async {
    final identity = await _authorizer.require(request, Permission.createEmployee);
    final CreateEmployeeRequest body;
    try {
      body = CreateEmployeeRequest.fromJson(await readJsonObject(request));
    } on FormatException catch (e) {
      throw ApiException.badRequest(e.message);
    }
    if (body.companyIds.isNotEmpty) {
      throw const ApiException.validation(CreateEmployeeRequest.fieldCompanyIds, 'Use a company-scoped request when selecting companies.');
    }
    return jsonResponse((await _employees.create(identity.userId, null, body)).toJson(), statusCode: 201);
  }

  Future<Response> _linkFirstCompany(Request request, String companyId, String userId) async {
    final id = _companyId(companyId);
    final identity = await _authorizer.require(request, Permission.manageEmployeeAssignments);
    await _authorizer.require(request, Permission.manageEmployeeAssignments, companyId: id);
    await _employees.linkFirstCompany(identity.userId, _id(userId), id);
    return Response(204);
  }

  Future<Response> _checkImport(Request request, String companyId) async {
    final id = _companyId(companyId);
    await _authorizer.require(request, Permission.createEmployee, companyId: id);
    final check = await _import.check(id, await _importBody(request));
    return jsonResponse(check.toJson());
  }

  Future<Response> _runImport(Request request, String companyId) async {
    final id = _companyId(companyId);
    final identity = await _authorizer.require(request, Permission.createEmployee, companyId: id);
    final result = await _import.import(identity.userId, id, await _importBody(request));
    return jsonResponse(result.toJson());
  }

  static Future<EmployeeImportRequest> _importBody(Request request) async {
    try {
      return EmployeeImportRequest.fromJson(await readJsonObject(request));
    } on FormatException catch (e) {
      throw ApiException.badRequest(e.message);
    }
  }

  static int _companyId(String raw) => pathId(raw, 'No such company.');

  static int _id(String raw) => pathId(raw, 'No such employee.');
}
