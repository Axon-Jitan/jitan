import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:jitan_models/jitan_models.dart';

import '../activities/activity_service.dart';
import '../audit/audit_event.dart';
import '../audit/audit_log_repository.dart';
import '../auth/device_id.dart';
import '../database/sql_executor.dart';
import '../http/api_exception.dart';
import '../temporary_qr/temporary_qr_service.dart';
import '../time_registration/time_registration_write_service.dart';
import '../time_registration/workplace_clock.dart';
import 'terminal_presence.dart';
import 'terminal_repository.dart';

/// What the tablet itself does (Figma `1489:2` …, D18, D41, D42, GAP-09):
/// connect with a temporary QR, then register whoever scans their Terminal QR,
/// from any company. It holds a secret of its own, stored hashed as its kiosk
/// user's password. An employee's first scan of the day
/// checks in; a later one asks "Check out, or change project?" when they can
/// choose a project, and checks out when they can't (product owner,
/// 2026-12-18). A repeat within [repeatWindow] changes nothing, so a double
/// scan can't end someone's day. Nothing works offline:
/// a scan the server didn't answer registered nothing.
class TerminalDeviceService {
  TerminalDeviceService({
    required this._terminals,
    required this._presence,
    required this._temporaryQr,
    required this._writes,
    this._activities,
    required this._audit,
    required this._transactions,
    required this._executor,
    required this._clock,
    DateTime Function()? now,
    Random? random,
    this.maxScanAge = const Duration(minutes: 2),
    this.visitors = false,
  }) : _now = now ?? DateTime.now,
       _random = random ?? Random.secure();

  static const repeatWindow = Duration(minutes: 1);

  /// How old a scan may be when it arrives: the tablet keeps nothing offline
  /// (D42), so a scan is sent when it happens (review H1).
  final Duration maxScanAge;

  /// Whether this server has visitors (GAP-10); every terminal then offers
  /// them (for now, product owner 2026-12-17).
  final bool visitors;

  /// How far ahead of the server's clock a scan may be.
  static const _allowedClockSkew = Duration(minutes: 2);
  static const _secretBytes = 32;

  final TerminalRepository _terminals;
  final TerminalPresence _presence;
  final TemporaryQrService _temporaryQr;
  final TimeRegistrationWriteService _writes;

  /// `null` on a database without the proposed activity tables: a scan still
  /// starts and finishes the day, but nobody switches project there.
  final ActivityService? _activities;
  final AuditLogRepository _audit;
  final TransactionRunner _transactions;
  final SqlExecutor _executor;
  final WorkplaceClock _clock;
  final DateTime Function() _now;
  final Random _random;

  /// Connects this tablet; a tablet connected before is cut off.
  ///
  /// The same tablet may send the same QR again when the answer was lost
  /// ([isRetry]): it gets a new secret (only its hash is kept, so the first
  /// can't be sent again), and the pairing is not audited twice (review L6).
  Future<TerminalPairResponse> pair(TerminalPairRequest request) async => _temporaryQr.redeem(
    request.qrCode,
    TemporaryQrPurpose.terminalPairing,
    checkedDeviceId(request.deviceId, field: TerminalPairRequest.fieldDeviceId),
    (claims, {required isRetry}) async {
      final terminalId = claims.userId;
      final secret = base64Url.encode(List<int>.generate(_secretBytes, (_) => _random.nextInt(256))).replaceAll('=', '');
      final row = await _transactions.transaction((tx) async {
        final row = await _terminals.find(tx, terminalId);
        final kiosk = row?.kioskUserId;
        if (row == null || !row.isActive || kiosk == null) {
          throw const ApiException(410, ApiErrorCode.qrExpired, 'This terminal is no longer available.');
        }
        await _terminals.setSecret(tx, kiosk, _hash(secret));
        if (isRetry) return row;
        await _audit.record(
          tx,
          AuditEvent(type: AuditEventType.terminalPaired, actorUserId: null, references: {EventLogReference.device: terminalId}),
        );
        return row;
      });
      _presence.seen(terminalId, _now());
      return TerminalPairResponse(token: '$terminalId.$secret', terminal: _info(row));
    },
  );

  /// The terminal behind an `Authorization: Bearer` [token]; 401 otherwise.
  Future<TerminalRow> authenticate(String? token) async {
    final dot = token?.indexOf('.') ?? -1;
    final id = dot <= 0 ? null : int.tryParse(token!.substring(0, dot));
    final row = id == null ? null : await _terminals.find(_executor, id);
    final stored = row?.secretHash;
    if (row == null || stored == null || !_sameHash(stored, _hash(token!.substring(dot + 1)))) {
      throw const ApiException.unauthenticated('This tablet is not connected.');
    }
    _presence.seen(row.id, _now());
    return row;
  }

  /// The tablet's regular check-in; [authenticate] already noted the moment.
  TerminalInfo seen(TerminalRow terminal) => _info(terminal);

  Future<TerminalScanResult> scan(TerminalRow terminal, TerminalScanRequest request) async {
    final at = _toSecond(request.at);
    final owner = await _ownerAt(terminal, request.qrCode, at);
    // In or out, and the repeat window, are decided under the employee's lock,
    // against the day's latest start or finish (review H5, 2026-11-16). Shared
    // by every company: the day counts for the employee's default.
    final mine = await _activities?.mine(owner.id) ?? MyActivity.disabled;
    final scanned = await _writes.registerScan(
      owner.id,
      at,
      terminalId: terminal.id,
      repeatWindow: repeatWindow,
      // Unanswered, the question changes nothing: they stay checked in and
      // the next scan asks again.
      askBeforeFinish: !request.checkOut && _canChoose(mine),
      finishOnly: request.checkOut,
    );
    // A check-in may start the day's activity, so then it is read again.
    final unchanged = scanned.outcome == TerminalScanOutcome.checkOutOrProject;
    return _result(owner, scanned.outcome, scanned.at, mine: unchanged ? mine : null);
  }

  /// Someone with a project to choose is asked before checking out; with
  /// none, a scan checks out at once.
  static bool _canChoose(MyActivity mine) => mine.enabled && mine.projects.isNotEmpty;

  /// "What are you working on?", right after checking in (D19).
  Future<TerminalScanResult> switchTo(TerminalRow terminal, TerminalSwitchRequest request) async {
    final at = _toSecond(request.at);
    final owner = await _ownerAt(terminal, request.qrCode, at);
    final activities = _activities ?? (throw const ApiException.notFound('Switching is not available.'));
    await activities.switchTo(owner.id, SwitchActivityRequest(kind: request.kind, at: at, projectId: request.projectId));
    return _result(owner, TerminalScanOutcome.checkedIn, at);
  }

  /// Undo, right after a switch made by mistake: they are on what they were
  /// on before. Answers what they are on now, also when there was nothing
  /// left to take back.
  Future<TerminalScanResult> undoSwitch(TerminalRow terminal, TerminalUndoRequest request) async {
    final at = _toSecond(request.at);
    final owner = await _ownerAt(terminal, request.qrCode, at);
    final activities = _activities ?? (throw const ApiException.notFound('Switching is not available.'));
    await activities.undoSwitch(owner.id, at);
    return _result(owner, TerminalScanOutcome.checkedIn, at);
  }

  /// [mine] when already read for this answer: a scan changes the day, not
  /// the activities.
  Future<TerminalScanResult> _result(QrOwner owner, TerminalScanOutcome outcome, DateTime at, {MyActivity? mine}) async {
    mine ??= await _activities?.mine(owner.id) ?? MyActivity.disabled;
    final local = _clock.wallClockOf(at);
    return TerminalScanResult(
      outcome: outcome,
      timeLocal: '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}',
      firstName: owner.firstName,
      current: mine.current,
      projects: [
        for (final project in mine.projects)
          if (project.isRecent) project,
      ],
      canChoose: mine.enabled,
    );
  }

  /// "Another project": the active projects whose number, name or place has
  /// every word of the search, for the employee whose QR it is. Matched here,
  /// not in SQL: the words never reach a statement.
  Future<TerminalProjectList> findProjects(TerminalRow terminal, TerminalProjectsRequest request) async {
    if (request.search.length > TerminalProjectsRequest.maxSearchLength) {
      throw const ApiException.validation(TerminalProjectsRequest.fieldSearch, 'That search is too long.');
    }
    final owner = await _ownerAt(terminal, request.qrCode, _toSecond(request.at));
    final activities = _activities ?? (throw const ApiException.notFound('Projects are not available.'));
    final words = request.search.toLowerCase().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    bool has(MyProject p) {
      final text = '${p.name} ${p.placeName ?? ''}'.toLowerCase();
      return words.every(text.contains);
    }

    return TerminalProjectList(
      projects: (await activities.projects(owner.id)).where(has).take(TerminalProjectList.limit).toList(),
    );
  }

  /// The employee of [qrCode], allowed to scan here at [at]. The refusals are
  /// the tablet's screens.
  Future<QrOwner> _ownerAt(TerminalRow terminal, String qrCode, DateTime at) async {
    if (!terminal.isActive) {
      throw const ApiException(409, ApiErrorCode.terminalOff, 'Nobody can scan here right now.');
    }
    final now = _now().toUtc();
    if (at.isAfter(now.add(_allowedClockSkew))) {
      throw const ApiException.validation(TerminalScanRequest.fieldAt, 'A scan can’t be in the future.');
    }
    // Nothing is kept offline (D42): a scan is sent when it happens, so an older
    // one is refused rather than registered in the past (review H1, 2026-11-16).
    if (at.isBefore(now.subtract(maxScanAge))) {
      throw const ApiException.validation(TerminalScanRequest.fieldAt, 'A scan is sent when it happens.');
    }
    final owner = await _terminals.ownerOfQr(_executor, qrCode.trim());
    if (owner == null) throw const ApiException(400, ApiErrorCode.qrNotRecognised, 'This QR code isn’t recognised.');
    if (!owner.isActive) throw const ApiException(403, ApiErrorCode.employeeUnavailable, 'This account can’t register.');
    return owner;
  }

  TerminalInfo _info(TerminalRow row) => TerminalInfo(
    id: row.id,
    name: row.name,
    canScan: row.isActive,
    visitors: visitors && row.type.name == TerminalRepository.officeTypeName,
  );

  static DateTime _toSecond(DateTime at) =>
      DateTime.fromMillisecondsSinceEpoch(at.millisecondsSinceEpoch ~/ 1000 * 1000, isUtc: true);

  /// The secret is long and random, so a plain hash is enough.
  static String _hash(String secret) => sha256.convert(utf8.encode(secret)).toString();

  static bool _sameHash(String a, String b) {
    if (a.length != b.length) return false;
    var difference = 0;
    for (var i = 0; i < a.length; i++) {
      difference |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
    }
    return difference == 0;
  }
}
