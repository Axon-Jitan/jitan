import 'dart:convert';
import 'dart:typed_data';

import 'package:jitan_models/jitan_models.dart';

import '../audit/audit_event.dart';
import '../audit/audit_log_repository.dart';
import '../database/sql_executor.dart';
import '../http/api_exception.dart';
import '../reports/report_period.dart';
import '../terminals/terminal_repository.dart';
import '../time_registration/workplace_clock.dart';
import 'visit_repository.dart';

/// Visitors (roadmap §29, D18): they check in and out at a terminal (for now any),
/// and HR sees who is inside. A visitor is not a user and belongs to no
/// company. The tablet learns nothing it wasn't told: a visit is found again
/// only by the phone number given on arrival, compared by its digits here,
/// never in SQL.
///
/// PROPOSAL (ERD_GAPS GAP-10): runs on the proposed `tblVisit`, only with
/// `JITAN_DEV_VISITORS=true`. A visitor may leave a face photo for reception;
/// it is kept for [VisitRules.photoKeptFor] from their arrival (product
/// owner, 2026-12-17), then cleared by [clearOldPhotos] and never shown.
class VisitService {
  VisitService({
    required this._visits,
    required this._terminals,
    required this._audit,
    required this._transactions,
    required this._executor,
    required this._clock,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  /// The same visitor sent twice (a double tap, a retry) is one visit.
  static const repeatWindow = Duration(minutes: 2);

  /// How far from the server's clock a tablet's moment may be: nothing is
  /// kept offline (D42), so it is sent when it happens.
  static const _allowedClockSkew = Duration(minutes: 2);

  final VisitRepository _visits;
  final TerminalRepository _terminals;
  final AuditLogRepository _audit;
  final TransactionRunner _transactions;
  final SqlExecutor _executor;
  final WorkplaceClock _clock;
  final DateTime Function() _now;

  /// Whether visitors check in at [terminal]: for now every terminal, office,
  /// workshop and vehicle alike (product owner, 2026-12-17; was office only, D18).
  static bool offeredAt(TerminalRow terminal) => true;

  Future<TabletVisit> checkIn(TerminalRow terminal, VisitCheckInRequest request) async {
    _checkTerminal(terminal);
    _checkDetails(request);
    final at = _moment(request.at);
    final digits = VisitRules.phoneDigits(request.phone);
    final row = await _transactions.transaction((tx) async {
      // One check-in at a time per tablet, so a repeat finds the first.
      if (!await _terminals.lock(tx, terminal.id)) throw const ApiException.notFound('No such terminal.');
      for (final open in await _visits.open(tx)) {
        if (VisitRules.phoneDigits(open.phone) == digits &&
            open.name.toLowerCase() == request.name.toLowerCase() &&
            at.difference(open.arrival).abs() <= repeatWindow) {
          return open;
        }
      }
      final id = await _visits.insert(tx, (
        name: request.name,
        phone: request.phone,
        host: request.host,
        company: request.company,
        plate: request.plate,
        photo: request.photo,
        arrival: at,
        terminalId: terminal.id,
      ));
      await _audit.record(
        tx,
        AuditEvent(
          type: AuditEventType.visitorCheckedIn,
          actorUserId: null,
          references: {EventLogReference.visit: id, EventLogReference.device: terminal.id},
        ),
      );
      return (await _visits.find(tx, id))!;
    });
    return _forTablet(row, row.arrival);
  }

  /// The visitors still inside who gave [request]'s phone number.
  Future<TabletVisitList> find(TerminalRow terminal, VisitFindRequest request) async {
    _checkTerminal(terminal);
    _checkPhone(request.phone);
    final digits = VisitRules.phoneDigits(request.phone);
    return TabletVisitList(
      visits: [
        for (final open in await _visits.open(_executor))
          if (VisitRules.phoneDigits(open.phone) == digits) _forTablet(open, open.arrival),
      ],
    );
  }

  Future<TabletVisit> checkOut(TerminalRow terminal, VisitCheckOutRequest request) async {
    _checkTerminal(terminal);
    _checkPhone(request.phone);
    final at = _moment(request.at);
    final digits = VisitRules.phoneDigits(request.phone);
    final row = await _leave(
      request.visitId,
      at,
      actorUserId: null,
      terminalId: terminal.id,
      // The same refusal for a wrong number as for no visit: nothing is told.
      allowed: (visit) => VisitRules.phoneDigits(visit.phone) == digits,
    );
    return _forTablet(row, row.departure!);
  }

  /// HR's Visitors page (Figma `1762:2`): everyone still inside, and the
  /// visits that began from [from] to [to], workplace dates both included
  /// (400 for a missing, malformed, reversed or too long period). Each newest
  /// first.
  Future<VisitListResponse> list({required String? from, required String? to}) async {
    final (:first, :last) = ReportPeriod.parse(from, to);
    final now = _now().toUtc();
    final start = _clock.utcOf(DateTime(first.year, first.month, first.day));
    final end = _clock.utcOf(DateTime(last.year, last.month, last.day + 1));
    final inside = await _visits.open(_executor);
    final visits = await _visits.between(_executor, start, end);
    return VisitListResponse(
      inside: [for (final row in inside.reversed) _forHr(row, now)],
      visits: [for (final row in visits) _forHr(row, now)],
    );
  }

  /// A visitor's face photo for HR, in base64; 404 when there is none or it
  /// is older than [VisitRules.photoKeptFor].
  Future<VisitPhotoResponse> photo(int visitId) async {
    final photo = await _visits.photo(_executor, visitId, _photosSince());
    if (photo == null) throw const ApiException.notFound('No photo.');
    return VisitPhotoResponse(photo: photo);
  }

  /// Clears every photo older than [VisitRules.photoKeptFor]. Run at start
  /// and every hour; reads never show an older one meanwhile. Answers how
  /// many were cleared.
  Future<int> clearOldPhotos() => _visits.clearPhotos(_executor, _photosSince());

  /// HR removes a visitor's photo at their request (product owner,
  /// 2026-12-17), audited under HR's name. The visit stays. A visit with no
  /// photo left is answered as it is, so a repeat is harmless.
  Future<Visit> removePhoto(int actorUserId, int visitId) async {
    final row = await _transactions.transaction((tx) async {
      if (!await _visits.lock(tx, visitId)) throw const ApiException.notFound('No such visit.');
      final visit = (await _visits.find(tx, visitId))!;
      if (!visit.hasPhoto) return visit;
      await _visits.clearPhoto(tx, visitId);
      await _audit.record(
        tx,
        AuditEvent(
          type: AuditEventType.visitorPhotoRemoved,
          actorUserId: actorUserId,
          references: {EventLogReference.visit: visitId},
        ),
      );
      return (await _visits.find(tx, visitId))!;
    });
    return _forHr(row, _now().toUtc());
  }

  DateTime _photosSince() => _now().toUtc().subtract(VisitRules.photoKeptFor);

  /// HR checks out a visitor who left without doing so.
  Future<Visit> checkOutByHr(int actorUserId, int visitId) async {
    final now = _toSecond(_now().toUtc());
    return _forHr(await _leave(visitId, now, actorUserId: actorUserId, allowed: (_) => true), now);
  }

  /// Ends the visit at [at]. A visit that already ended stays as it was and
  /// is not audited again, so a repeat is harmless.
  Future<VisitRow> _leave(
    int visitId,
    DateTime at, {
    required int? actorUserId,
    int? terminalId,
    required bool Function(VisitRow) allowed,
  }) => _transactions.transaction((tx) async {
    const missing = ApiException.notFound('No such visit.');
    if (!await _visits.lock(tx, visitId)) throw missing;
    final visit = (await _visits.find(tx, visitId))!;
    if (!allowed(visit)) throw missing;
    if (visit.departure != null) return visit;
    if (at.isBefore(visit.arrival)) {
      throw const ApiException.validation(VisitCheckInRequest.fieldAt, 'A visit can’t end before it began.');
    }
    await _visits.setDeparture(tx, visitId, at);
    await _audit.record(
      tx,
      AuditEvent(
        type: AuditEventType.visitorCheckedOut,
        actorUserId: actorUserId,
        references: {EventLogReference.visit: visitId, EventLogReference.device: ?terminalId},
      ),
    );
    return (await _visits.find(tx, visitId))!;
  });

  void _checkTerminal(TerminalRow terminal) {
    if (!offeredAt(terminal)) throw const ApiException.notFound('Visitors don’t check in at this terminal.');
    if (!terminal.isActive) {
      throw const ApiException(409, ApiErrorCode.terminalOff, 'Nobody can check in here right now.');
    }
  }

  static void _checkDetails(VisitCheckInRequest request) {
    _checkText(VisitCheckInRequest.fieldName, request.name, VisitRules.maxNameLength, required: true);
    _checkPhone(request.phone);
    _checkText(VisitCheckInRequest.fieldHost, request.host, VisitRules.maxHostLength, required: true);
    _checkText(VisitCheckInRequest.fieldCompany, request.company ?? '', VisitRules.maxCompanyLength);
    _checkText(VisitCheckInRequest.fieldPlate, request.plate ?? '', VisitRules.maxPlateLength);
    if (request.photo case final photo?) _checkPhoto(photo);
  }

  static void _checkPhoto(String photo) {
    Uint8List? bytes;
    try {
      bytes = base64Decode(photo);
    } on FormatException {
      bytes = null;
    }
    if (bytes == null || !VisitRules.isPhoto(bytes)) {
      throw const ApiException.validation(VisitCheckInRequest.fieldPhoto, 'The photo must be a JPEG of at most 300 KB.');
    }
  }

  static void _checkText(String field, String value, int maxLength, {bool required = false}) {
    if (required && value.isEmpty) throw ApiException.validation(field, 'This is required.');
    if (value.length > maxLength) throw ApiException.validation(field, 'At most $maxLength characters.');
  }

  static void _checkPhone(String phone) {
    if (phone.length > VisitRules.maxPhoneLength || !VisitRules.isPhone(phone)) {
      throw const ApiException.validation(VisitCheckInRequest.fieldPhone, 'Enter a phone number.');
    }
  }

  /// [at] to the second, refused when it is not now.
  DateTime _moment(DateTime at) {
    final now = _now().toUtc();
    if (at.isAfter(now.add(_allowedClockSkew)) || at.isBefore(now.subtract(_allowedClockSkew))) {
      throw const ApiException.validation(VisitCheckInRequest.fieldAt, 'A visit is registered when it happens.');
    }
    return _toSecond(at);
  }

  TabletVisit _forTablet(VisitRow row, DateTime at) =>
      TabletVisit(id: row.id, name: row.name, host: row.host, timeLocal: _time(at));

  Visit _forHr(VisitRow row, DateTime now) {
    final day = _day(row.arrival);
    final departure = row.departure;
    return Visit(
      id: row.id,
      name: row.name,
      phone: row.phone,
      host: row.host,
      company: row.company,
      plate: row.plate,
      arrival: row.arrival,
      departure: departure,
      day: day,
      isToday: day == _day(now),
      arrivalLocal: _time(row.arrival),
      departureLocal: departure == null ? null : _time(departure),
      terminalName: row.terminalName,
      hasPhoto: row.hasPhoto && !row.arrival.isBefore(_photosSince()),
    );
  }

  String _time(DateTime utc) {
    final local = _clock.wallClockOf(utc);
    return '${_two(local.hour)}:${_two(local.minute)}';
  }

  String _day(DateTime utc) {
    final local = _clock.wallClockOf(utc);
    return '${local.year.toString().padLeft(4, '0')}-${_two(local.month)}-${_two(local.day)}';
  }

  static String _two(int value) => value.toString().padLeft(2, '0');

  static DateTime _toSecond(DateTime at) =>
      DateTime.fromMillisecondsSinceEpoch(at.millisecondsSinceEpoch ~/ 1000 * 1000, isUtc: true);
}
