import 'package:jitan_models/jitan_models.dart';

import '../audit/audit_event.dart';
import '../audit/audit_log_repository.dart';
import '../database/database_exception.dart';
import '../database/sql_executor.dart';
import '../http/api_exception.dart';
import '../projects/project_repository.dart';
import 'location_repository.dart';

/// HR/Admin managing locations (Figma `1465:2` … `1465:846`, D36). The ERD
/// has no link from an address to a company yet (GAP-03), so locations are
/// one shared list. Every change is audited in the same transaction; an
/// action that changes nothing is not.
///
/// An internal project is an address at its workshop's pin, with no link to
/// it (D44): when a workshop's address or pin changes, its projects move
/// along in the same transaction, so they stay with it.
class LocationService {
  LocationService({
    required this._locations,
    required this._audit,
    required this._transactions,
    required this._executor,
    this._projects = const ProjectRepository(),
  });

  final LocationRepository _locations;
  final ProjectRepository _projects;
  final AuditLogRepository _audit;
  final TransactionRunner _transactions;
  final SqlExecutor _executor;

  /// The workplaces, for the Locations page: projects' client sites are
  /// managed on the Projects page (D44).
  Future<List<Location>> all() => _locations.all(_executor, withProjects: false);

  /// What a phone watches: every active place with a usable pin, the client
  /// sites of projects included, so arriving there is recognised (D40, D44).
  Future<List<Location>> recognised() async => [
    for (final location in await _locations.all(_executor))
      if (location.isActive && location.point != null) location,
  ];

  Future<Location> create(int actorUserId, LocationRequest request) async {
    final location = validated(request);
    final keys = await _write(location, (tx) async {
      if (await _locations.nameTaken(tx, location.name)) throw _nameTaken(location);
      final keys = await _locations.insert(tx, location);
      await _record(tx, AuditEventType.locationCreated, actorUserId, keys);
      return keys;
    });
    return find(keys.addressId);
  }

  Future<Location> update(int actorUserId, int locationId, LocationRequest request) async {
    // An area that stays as it was is not checked again: a location from
    // before the limit of ${LocationRequest.maxRadiusMeters} m keeps its own until HR changes it.
    final location = validated(request, checkArea: false);
    await _write(location, (tx) async {
      final (current, keys) = await _lock(tx, locationId);
      if (location.radiusMeters != current.radiusMeters) checkArea(location.radiusMeters);
      if (_same(current, location)) return;
      if (await _locations.nameTaken(tx, location.name, exceptAddressId: keys.addressId)) throw _nameTaken(location);
      await _locations.update(tx, keys, location);
      await _record(tx, AuditEventType.locationChanged, actorUserId, keys);
      if (!_samePlace(current, location)) await _moveProjects(tx, actorUserId, current, location);
    });
    return find(locationId);
  }

  /// The internal projects at the workshop's old pin get its new address and
  /// pin, each audited. Not for a project's own client site, and not while
  /// another workplace still has its pin there: then they stay with that one.
  Future<void> _moveProjects(SqlExecutor tx, int actorUserId, Location workshop, LocationRequest moved) async {
    final from = ProjectRepository.coordinatesOf(workshop.point);
    if (from == null || await _projects.find(tx, workshop.id) != null) return;
    final workplaces = await _locations.all(tx, withProjects: false);
    if (workplaces.any((w) => w.id != workshop.id && ProjectRepository.coordinatesOf(w.point) == from)) return;
    for (final projectId in await _projects.internalAt(tx, from)) {
      await _projects.moveInternal(tx, projectId, moved);
      await _audit.record(
        tx,
        AuditEvent(
          type: AuditEventType.projectChanged,
          actorUserId: actorUserId,
          references: {EventLogReference.address: projectId},
        ),
      );
    }
  }

  Future<Location> setActive(int actorUserId, int locationId, {required bool active}) async {
    await _transactions.transaction((tx) async {
      final (current, keys) = await _lock(tx, locationId);
      if (current.isActive == active) return;
      await _locations.setActive(tx, locationId, active: active);
      await _record(
        tx,
        active ? AuditEventType.locationReactivated : AuditEventType.locationDeactivated,
        actorUserId,
        keys,
      );
    });
    return find(locationId);
  }

  Future<Location> find(int locationId) async =>
      await _locations.find(_executor, locationId) ?? (throw _notFound(locationId));

  Future<(Location, LocationKeys)> _lock(SqlExecutor tx, int locationId) async =>
      await _locations.lock(tx, locationId) ?? (throw _notFound(locationId));

  /// Address names (locations and projects) are added and changed one at a
  /// time (named lock, review M7): a name in use is checked ignoring capitals
  /// and accents (CLARIFY-16); the unique key still catches an exact match.
  static const nameLock = 'address-name';

  Future<T> _write<T>(LocationRequest location, Future<T> Function(SqlExecutor tx) action) async {
    try {
      return await _transactions.transaction(action, serializedBy: nameLock);
    } on DatabaseQueryException catch (e) {
      if (e.isDuplicateKey) throw _nameTaken(location);
      if (e.isValueTooLong) throw const ApiException.badRequest('A value is longer than allowed.');
      rethrow;
    }
  }

  static ApiException _nameTaken(LocationRequest location) => ApiException(
        409,
        ApiErrorCode.duplicateLocationName,
        'A location named "${location.name}" already exists.',
        field: LocationRequest.fieldName,
      );

  Future<void> _record(SqlExecutor tx, AuditEventType type, int actorUserId, LocationKeys keys) => _audit.record(
    tx,
    AuditEvent(
      type: type,
      actorUserId: actorUserId,
      references: {
        EventLogReference.address: keys.addressId,
        EventLogReference.geofence: keys.geofenceId,
        EventLogReference.geofenceAddress: keys.geofenceAddressId,
      },
    ),
  );

  static bool _same(Location current, LocationRequest next) =>
      current.name == next.name && current.radiusMeters == next.radiusMeters && _samePlace(current, next);

  /// The address and the pin, which a workshop's projects copy.
  static bool _samePlace(Location current, LocationRequest next) =>
      current.street == next.street &&
      current.number == next.number &&
      current.box == next.box &&
      current.zipcode == next.zipcode &&
      current.city == next.city &&
      current.point != null &&
      LocationRepository.formatCoordinates(current.point!) == LocationRepository.formatCoordinates(next.point);

  /// 400 naming the area when it is outside what HR can choose.
  static void checkArea(int radiusMeters) {
    if (radiusMeters < LocationRequest.minRadiusMeters || radiusMeters > LocationRequest.maxRadiusMeters) {
      throw const ApiException.validation(
        LocationRequest.fieldRadius,
        'The area must be ${LocationRequest.minRadiusMeters} to ${LocationRequest.maxRadiusMeters} metres.',
      );
    }
  }

  /// The request with trimmed texts and empty optional ones as `null`; 400
  /// naming the field otherwise. [checkArea] is off where the area may stay
  /// as it was.
  static LocationRequest validated(LocationRequest r, {bool checkArea = true}) {
    final name = _required(r.name, LocationRequest.fieldName, LocationRequest.maxNameLength, 'a name');
    final street = _required(r.street, LocationRequest.fieldStreet, LocationRequest.maxStreetLength, 'a street');
    if (!r.point.isValid) {
      throw const ApiException.validation(LocationRequest.fieldPoint, 'Place the pin on the map.');
    }
    if (checkArea) LocationService.checkArea(r.radiusMeters);
    return LocationRequest(
      name: name,
      street: street,
      number: _optional(r.number, LocationRequest.fieldNumber, LocationRequest.maxNumberLength),
      box: _optional(r.box, LocationRequest.fieldBox, LocationRequest.maxBoxLength),
      zipcode: _optional(r.zipcode, LocationRequest.fieldZipcode, LocationRequest.maxZipcodeLength),
      city: _optional(r.city, LocationRequest.fieldCity, LocationRequest.maxCityLength),
      point: r.point,
      radiusMeters: r.radiusMeters,
    );
  }

  static String _required(String raw, String field, int max, String what) {
    final value = raw.trim();
    if (value.isEmpty) throw ApiException.validation(field, 'Enter $what.');
    return _short(value, field, max);
  }

  static String? _optional(String? raw, String field, int max) {
    final value = raw?.trim();
    if (value == null || value.isEmpty) return null;
    return _short(value, field, max);
  }

  static String _short(String value, String field, int max) {
    if (value.runes.length > max) throw ApiException.validation(field, 'Use at most $max characters.');
    return value;
  }

  static ApiException _notFound(int id) => ApiException.notFound('Location $id does not exist.');
}
