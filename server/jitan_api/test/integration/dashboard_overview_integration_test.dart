@Tags(['integration'])
library;

import 'package:jitan_api/src/audit/audit_event.dart';
import 'package:jitan_api/src/audit/audit_history_repository.dart';
import 'package:jitan_api/src/audit/audit_log_repository.dart';
import 'package:jitan_api/src/database/database.dart';
import 'package:jitan_api/src/reports/dashboard_changes.dart';
import 'package:jitan_api/src/reports/dashboard_company_overview.dart';
import 'package:jitan_api/src/terminals/terminal_presence.dart';
import 'package:jitan_api/src/terminals/terminal_repository.dart';
import 'package:jitan_api/src/visitors/visit_repository.dart';
import 'package:test/test.dart';

import '../support/test_database.dart';

/// The Dashboard's company overview and Recent changes against MySQL: the
/// audit trail read back with its names, tablets' scans, and visitors where
/// the proposed `tblVisit` exists (GAP-10).
void main() {
  final skip = TestDatabase.skipReason;
  if (skip != null) {
    test('integration tests', () {}, skip: skip);
    return;
  }

  late Database db;
  final stamp = DateTime.now().microsecondsSinceEpoch % 100000000;
  final users = <int>[];

  setUpAll(() => db = TestDatabase.connect());

  tearDownAll(() async {
    for (final id in users) {
      const where = 'e.userIDTarget = :u OR e.userIDInit = :u';
      await db.execute(
        'DELETE t FROM tblEventLogEventType t JOIN tblEventLog e ON e.eventLogID = t.eventLogID WHERE $where',
        {'u': id},
      );
      await db.execute('DELETE e FROM tblEventLog e WHERE $where', {'u': id});
      await db.execute('DELETE FROM tblUser WHERE userID = :u', {'u': id});
    }
    await db.close();
  });

  Future<int> newUser(String first, String last) async {
    final id = (await db.execute(
      'INSERT INTO tblUser (userName, userSurname, userCode, userActive, userMFD) VALUES (:n, :s, :c, 1, 0)',
      {'n': first, 's': last, 'c': 'DO$stamp${users.length}'},
    )).lastInsertId;
    users.add(id);
    return id;
  }

  test('an employee added by HR comes back with who did it and whom, and counts as new', () async {
    final hr = await newUser('[DEV] Hanne', 'HR');
    final ole = await newUser('[DEV] Ole', 'Berg');
    final before = DateTime.now().toUtc().subtract(const Duration(minutes: 1));
    await db.transaction(
      (tx) => const AuditLogRepository().record(
        tx,
        AuditEvent(type: AuditEventType.employeeCreated, actorUserId: hr, references: {EventLogReference.user: ole}),
      ),
    );
    final typed = (await db.query(
      'SELECT 1 FROM tblEventType WHERE eventTypeName = :n',
      {'n': AuditEventType.employeeCreated.typeName},
    )).isNotEmpty;

    final rows = await const AuditHistoryRepository().latest(
      db,
      DashboardChanges.kinds,
      sinceUtc: before,
      limit: DashboardChanges.readAtMost,
    );
    final created = await const AuditHistoryRepository().targetsOf(
      db,
      AuditEventType.employeeCreated.typeName,
      before,
      DateTime.now().toUtc().add(const Duration(minutes: 1)),
    );

    // Without its tblEventType row an event has no name to be found by (CLARIFY-11).
    if (!typed) {
      markTestSkipped('tblEventType has no "employee.created" here');
      return;
    }
    final row = rows.firstWhere((r) => r.targetId == ole);
    expect((row.kind, row.actorId, row.actorFirstName, row.targetFirstName, row.targetLastName), (
      'employee.created',
      hr,
      '[DEV] Hanne',
      '[DEV] Ole',
      'Berg',
    ));
    expect(created, contains(ole));
  });

  test('tablets: scans between two moments, none for a tablet without', () async {
    final now = DateTime.now().toUtc();
    expect(await const TerminalRepository().scansBetween(db, [-1], now.subtract(const Duration(days: 1)), now), isEmpty);
    final overview = DashboardCompanyOverview(executor: db, presence: TerminalPresence());
    final places = await overview.places(now.subtract(const Duration(days: 1)), now);
    expect(places.workplaces, greaterThanOrEqualTo(0));
    expect(places.tablets.every((t) => t.scansToday >= 0 && t.lastSeen == null), isTrue);
  });

  test('visitors are counted where tblVisit exists, and absent otherwise', () async {
    final now = DateTime.now().toUtc();
    final none = DashboardCompanyOverview(executor: db, presence: TerminalPresence());
    expect(
      await none.visitors(todayFromUtc: now, todayToUtc: now, periodFromUtc: now, periodToUtc: now),
      isNull,
    );
    final here = (await db.query(
      "SELECT 1 FROM information_schema.TABLES WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'tblVisit'",
    )).isNotEmpty;
    if (!here) {
      markTestSkipped('tblVisit is not in this database (GAP-10 proposal)');
      return;
    }
    final counts = await DashboardCompanyOverview(
      executor: db,
      presence: TerminalPresence(),
      visits: const VisitRepository(),
    ).visitors(
      todayFromUtc: now.subtract(const Duration(days: 1)),
      todayToUtc: now,
      periodFromUtc: now.subtract(const Duration(days: 30)),
      periodToUtc: now,
    );
    expect(counts!.inPeriod, greaterThanOrEqualTo(counts.today));
    expect(counts.inside, greaterThanOrEqualTo(0));
  });
}
