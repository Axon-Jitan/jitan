import '../database/sql_executor.dart';
import '../database/sql_in_list.dart';
import '../time_records/time_record_repository.dart';

/// One event from `tblEventLog` with the names a sentence about it needs:
/// who did it, the employee it was about, and the group, company, place
/// (`tblAddress`) or tablet (`tblDevice`) it names. Times are UTC.
typedef AuditHistoryRow = ({
  int id,
  DateTime at,
  String kind,
  int? actorId,
  String? actorFirstName,
  String? actorCode,
  int? targetId,
  String? targetFirstName,
  String? targetLastName,
  String? targetCode,
  int? companyId,
  String? groupName,
  String? companyName,
  String? addressName,
  String? deviceName,
});

/// Reads the audit trail back (the Dashboard's Recent changes and its new
/// people). Writing stays in [AuditLogRepository]. Event names come from
/// the code, each a bound placeholder; nothing from a request is built into
/// the SQL (ENGINEERING_RULES §28a).
class AuditHistoryRepository {
  const AuditHistoryRepository();

  /// The newest events of [kinds] since [sinceUtc], newest first, at most
  /// [limit] (a number written in the code).
  Future<List<AuditHistoryRow>> latest(
    SqlExecutor executor,
    List<String> kinds, {
    required DateTime sinceUtc,
    required int limit,
  }) async {
    if (kinds.isEmpty) return const [];
    final names = SqlInList('k', kinds);
    final rows = await executor.query(
      'SELECT e.eventLogID, e.eventLogTimestamp, t.eventTypeName, e.userIDInit, ai.userName AS actorName, '
      'ai.userCode AS actorCode, e.userIDTarget, ut.userName AS targetName, ut.userSurname AS targetSurname, '
      'ut.userCode AS targetCode, e.companyID, g.groupName, c.companyName, a.addressLogicalName, d.deviceName '
      'FROM tblEventLog e '
      'JOIN tblEventLogEventType et ON et.eventLogID = e.eventLogID '
      'AND et.eventLogEventTypeActive = 1 AND et.eventLogEventTypeMFD = 0 '
      'JOIN tblEventType t ON t.eventTypeID = et.eventTypeID AND t.eventTypeName IN (${names.placeholders}) '
      'LEFT JOIN tblUser ai ON ai.userID = e.userIDInit '
      'LEFT JOIN tblUser ut ON ut.userID = e.userIDTarget '
      'LEFT JOIN tblGroup g ON g.groupID = e.groupID '
      'LEFT JOIN tblCompany c ON c.companyID = e.companyID '
      'LEFT JOIN tblAddress a ON a.addressID = e.addressID '
      'LEFT JOIN tblDevice d ON d.deviceID = e.deviceID '
      'WHERE e.eventLogTimestamp >= :since '
      'ORDER BY e.eventLogTimestamp DESC, e.eventLogID DESC LIMIT ${limit.abs()}',
      {...names.params, 'since': TimeRecordRepository.sqlDateTime(sinceUtc)},
    );
    return [
      for (final row in rows)
        (
          id: row.readInt('eventLogID'),
          at: row.readUtcDateTime('eventLogTimestamp'),
          kind: row.readString('eventTypeName'),
          actorId: row.readOptionalInt('userIDInit'),
          actorFirstName: row.readOptionalString('actorName'),
          actorCode: row.readOptionalString('actorCode'),
          targetId: row.readOptionalInt('userIDTarget'),
          targetFirstName: row.readOptionalString('targetName'),
          targetLastName: row.readOptionalString('targetSurname'),
          targetCode: row.readOptionalString('targetCode'),
          companyId: row.readOptionalInt('companyID'),
          groupName: row.readOptionalString('groupName'),
          companyName: row.readOptionalString('companyName'),
          addressName: row.readOptionalString('addressLogicalName'),
          deviceName: row.readOptionalString('deviceName'),
        ),
    ];
  }

  /// The employees an event of [kind] was about from [fromUtc] to [toUtc]
  /// (not included), each once.
  Future<Set<int>> targetsOf(SqlExecutor executor, String kind, DateTime fromUtc, DateTime toUtc) async {
    final rows = await executor.query(
      'SELECT DISTINCT e.userIDTarget FROM tblEventLog e '
      'JOIN tblEventLogEventType et ON et.eventLogID = e.eventLogID '
      'AND et.eventLogEventTypeActive = 1 AND et.eventLogEventTypeMFD = 0 '
      'JOIN tblEventType t ON t.eventTypeID = et.eventTypeID AND t.eventTypeName = :kind '
      'WHERE e.userIDTarget IS NOT NULL AND e.eventLogTimestamp >= :from AND e.eventLogTimestamp < :to',
      {'kind': kind, 'from': TimeRecordRepository.sqlDateTime(fromUtc), 'to': TimeRecordRepository.sqlDateTime(toUtc)},
    );
    return {for (final row in rows) row.readInt('userIDTarget')};
  }
}
