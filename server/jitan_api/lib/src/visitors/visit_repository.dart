import '../database/db_row.dart';
import '../database/sql_executor.dart';
import '../time_records/time_record_repository.dart';

/// A visit as stored. Times are UTC.
typedef VisitRow = ({
  int id,
  String name,
  String phone,
  String host,
  String? company,
  String? plate,
  DateTime arrival,
  DateTime? departure,
  int terminalId,
  String terminalName,
  bool hasPhoto,
});

/// What a new visit holds.
typedef NewVisit = ({
  String name,
  String phone,
  String host,
  String? company,
  String? plate,
  String? photo,
  DateTime arrival,
  int terminalId,
});

/// Data access for visitors.
///
/// PROPOSAL (ERD_GAPS GAP-10): `tblVisit` exists only in the local database
/// (`dev/local-db/proposals/gap10_visitors.sql`); this is used only with
/// `JITAN_DEV_VISITORS=true`, which production refuses. A visitor is not a
/// user. No visit is deleted; a face photo is cleared after a week (product
/// owner, 2026-12-17). Every value is a bound parameter. Writes run in the
/// caller's transaction. Lists never read the photo itself.
class VisitRepository {
  const VisitRepository();

  static const _select =
      'SELECT v.visitID, v.visitName, v.visitPhone, v.visitHost, v.visitCompany, v.visitPlate, '
      'v.visitArrival, v.visitDeparture, v.deviceID, d.deviceName, (v.visitPhoto IS NOT NULL) AS hasPhoto '
      'FROM tblVisit v JOIN tblDevice d ON d.deviceID = v.deviceID '
      'WHERE v.visitActive = 1 AND v.visitMFD = 0';

  /// The most visits one answer holds.
  static const listLimit = 1000;

  Future<int> insert(SqlExecutor tx, NewVisit visit) async => (await tx.execute(
    'INSERT INTO tblVisit (visitName, visitPhone, visitHost, visitCompany, visitPlate, visitPhoto, visitArrival, '
    'deviceID, visitActive, visitMFD) VALUES (:name, :phone, :host, :company, :plate, :photo, :arrival, :device, 1, 0)',
    {
      'name': visit.name,
      'phone': visit.phone,
      'host': visit.host,
      'company': visit.company,
      'plate': visit.plate,
      'photo': visit.photo,
      'arrival': TimeRecordRepository.sqlDateTime(visit.arrival),
      'device': visit.terminalId,
    },
  )).lastInsertId;

  /// How many are still inside.
  Future<int> countOpen(SqlExecutor executor) async => (await executor.query(
    'SELECT COUNT(*) AS n FROM tblVisit v WHERE v.visitActive = 1 AND v.visitMFD = 0 AND v.visitDeparture IS NULL',
  )).first.readInt('n');

  /// How many visits began at or after [start] and before [end].
  Future<int> countBetween(SqlExecutor executor, DateTime start, DateTime end) async => (await executor.query(
    'SELECT COUNT(*) AS n FROM tblVisit v WHERE v.visitActive = 1 AND v.visitMFD = 0 '
    'AND v.visitArrival >= :start AND v.visitArrival < :end',
    {'start': TimeRecordRepository.sqlDateTime(start), 'end': TimeRecordRepository.sqlDateTime(end)},
  )).first.readInt('n');

  /// Everyone still inside, oldest first.
  Future<List<VisitRow>> open(SqlExecutor executor) async => (await executor.query(
    '$_select AND v.visitDeparture IS NULL ORDER BY v.visitArrival, v.visitID LIMIT $listLimit',
  )).map(_toRow).toList();

  /// Every visit that began at or after [start] and before [end], newest first.
  Future<List<VisitRow>> between(SqlExecutor executor, DateTime start, DateTime end) async => (await executor.query(
    '$_select AND v.visitArrival >= :start AND v.visitArrival < :end '
    'ORDER BY v.visitArrival DESC, v.visitID DESC LIMIT $listLimit',
    {'start': TimeRecordRepository.sqlDateTime(start), 'end': TimeRecordRepository.sqlDateTime(end)},
  )).map(_toRow).toList();

  Future<VisitRow?> find(SqlExecutor executor, int visitId) async {
    final rows = await executor.query('$_select AND v.visitID = :id', {'id': visitId});
    return rows.isEmpty ? null : _toRow(rows.first);
  }

  /// Locks the visit for the rest of the transaction; `false` when there is
  /// no such visit.
  Future<bool> lock(SqlExecutor tx, int visitId) async => (await tx.query(
    'SELECT visitID FROM tblVisit WHERE visitID = :id AND visitActive = 1 AND visitMFD = 0 FOR UPDATE',
    {'id': visitId},
  )).isNotEmpty;

  /// The face photo of a visit that began at or after [since], in base64;
  /// `null` when there is none.
  Future<String?> photo(SqlExecutor executor, int visitId, DateTime since) async {
    final rows = await executor.query(
      'SELECT visitPhoto FROM tblVisit WHERE visitID = :id AND visitActive = 1 AND visitMFD = 0 '
      'AND visitPhoto IS NOT NULL AND visitArrival >= :since',
      {'id': visitId, 'since': TimeRecordRepository.sqlDateTime(since)},
    );
    return rows.isEmpty ? null : rows.first.readOptionalString('visitPhoto');
  }

  /// Clears the photo of every visit that began before [before]; the
  /// visits stay. Answers how many were cleared.
  Future<int> clearPhotos(SqlExecutor executor, DateTime before) async => (await executor.execute(
    'UPDATE tblVisit SET visitPhoto = NULL WHERE visitPhoto IS NOT NULL AND visitArrival < :before',
    {'before': TimeRecordRepository.sqlDateTime(before)},
  )).affectedRows;

  /// Clears one visit's photo.
  Future<void> clearPhoto(SqlExecutor tx, int visitId) =>
      tx.execute('UPDATE tblVisit SET visitPhoto = NULL WHERE visitID = :id', {'id': visitId});

  Future<void> setDeparture(SqlExecutor tx, int visitId, DateTime departure) => tx.execute(
    'UPDATE tblVisit SET visitDeparture = :departure WHERE visitID = :id AND visitDeparture IS NULL',
    {'id': visitId, 'departure': TimeRecordRepository.sqlDateTime(departure)},
  );

  static VisitRow _toRow(DbRow row) => (
    id: row.readInt('visitID'),
    name: row.readString('visitName'),
    phone: row.readString('visitPhone'),
    host: row.readString('visitHost'),
    company: row.readOptionalString('visitCompany'),
    plate: row.readOptionalString('visitPlate'),
    arrival: row.readUtcDateTime('visitArrival'),
    departure: row.readOptionalUtcDateTime('visitDeparture'),
    terminalId: row.readInt('deviceID'),
    terminalName: row.readString('deviceName'),
    hasPhoto: row.readBool('hasPhoto'),
  );
}
