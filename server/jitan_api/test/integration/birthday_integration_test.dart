@Tags(['integration'])
library;

import 'package:jitan_api/src/audit/audit_log_repository.dart';
import 'package:jitan_api/src/birthdays/birthday_repository.dart';
import 'package:jitan_api/src/companies/company_repository.dart';
import 'package:jitan_api/src/database/database.dart';
import 'package:jitan_api/src/employees/employee_repository.dart';
import 'package:jitan_api/src/employees/employee_service.dart';
import 'package:jitan_api/src/groups/group_repository.dart';
import 'package:jitan_api/src/schedules/employee_schedule_sync.dart';
import 'package:jitan_api/src/temporary_qr/in_memory_temporary_token_store.dart';
import 'package:jitan_api/src/temporary_qr/temporary_qr_service.dart';
import 'package:jitan_api/src/temporary_qr/temporary_qr_tokens.dart';
import 'package:jitan_api/src/users/user_repository.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:test/test.dart';

import '../support/test_database.dart';

/// Birthdays on the proposed `tblUser.userBirthDay`/`userBirthMonth`
/// (GAP-17): skipped on a database without them. `[DEV-TEST]` fixtures are
/// removed afterwards.
void main() {
  final skip = TestDatabase.skipReason;
  if (skip != null) {
    test('integration tests', () {}, skip: skip);
    return;
  }

  late Database db;
  late bool columnsHere;
  late int companyId;
  late int actorId;
  final stamp = DateTime.now().microsecondsSinceEpoch % 100000000;

  setUpAll(() async {
    db = TestDatabase.connect();
    columnsHere = (await db.query(
      'SELECT COUNT(*) AS n FROM information_schema.COLUMNS '
      "WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'tblUser' AND COLUMN_NAME IN ('userBirthDay', 'userBirthMonth')",
    )).single.readInt('n') == 2;
    companyId = (await db.execute('INSERT INTO tblCompany (companyName, companyActive, companyMFD) VALUES (:n, 1, 0)', {
      'n': '[DEV-TEST] $stamp Company',
    })).lastInsertId;
    actorId = (await db.execute(
      'INSERT INTO tblUser (userName, userSurname, userCode, userQRcode, userActive, userMFD) '
      "VALUES ('[DEV-TEST]', 'Actor', :c, :q, 1, 0)",
      {'c': 'DB${stamp}ACT', 'q': 'DEV-TEST-B${stamp}ACT'},
    )).lastInsertId;
  });

  tearDownAll(() async {
    final users = await db.query("SELECT userID FROM tblUser WHERE userCode LIKE CONCAT(:p, '%')", {'p': 'DB$stamp'});
    for (final row in users) {
      final id = row.readInt('userID');
      final logs = await db.query('SELECT eventLogID FROM tblEventLog WHERE userIDTarget = :id OR userIDInit = :id', {'id': id});
      for (final log in logs) {
        await db.execute('DELETE FROM tblEventLogEventType WHERE eventLogID = :l', {'l': log.readInt('eventLogID')});
        await db.execute('DELETE FROM tblEventLog WHERE eventLogID = :l', {'l': log.readInt('eventLogID')});
      }
      await db.execute('DELETE FROM tblUserCompany WHERE userID = :id', {'id': id});
      await db.execute('DELETE FROM tblUser WHERE userID = :id', {'id': id});
    }
    await db.execute('DELETE FROM tblCompany WHERE companyID = :id', {'id': companyId});
    await db.close();
  });

  test('Add employee stores the day and month; details and the list read them back', () async {
    if (!columnsHere) {
      markTestSkipped('No proposed birthday columns in this database (dev/local-db/proposals/birthdays.sql).');
      return;
    }
    final birthdays = BirthdayRepository(db);
    final service = EmployeeService(
      employees: EmployeeRepository(db),
      companies: CompanyRepository(db),
      groups: GroupRepository(db),
      audit: const AuditLogRepository(),
      transactions: db,
      temporaryQr: TemporaryQrService(tokens: TemporaryQrTokens.withRandomKey(), store: InMemoryTemporaryTokenStore()),
      scheduleSync: const EmployeeScheduleSync(),
      birthdays: birthdays,
    );

    final hanne = await service.create(
      actorId,
      companyId,
      CreateEmployeeRequest(firstName: 'Hanne', lastName: 'Peeters', code: 'DB${stamp}H', birthday: Birthday.of(29, 2)),
    );
    final tom = await service.create(actorId, companyId, CreateEmployeeRequest(firstName: 'Tom', lastName: 'Claes', code: 'DB${stamp}T'));

    final stored = (await db.query('SELECT userBirthDay, userBirthMonth FROM tblUser WHERE userID = :id', {'id': hanne.id})).single;
    expect((stored.readInt('userBirthDay'), stored.readInt('userBirthMonth')), (29, 2));
    expect((await service.details(companyId, hanne.id)).birthday, Birthday.of(29, 2));
    expect((await service.details(companyId, tom.id)).birthday, isNull);
    expect(await birthdays.ofUsers([hanne.id, tom.id]), {hanne.id: Birthday.of(29, 2)});
    expect(await birthdays.ofUsers(const []), isEmpty);
    expect((await UserRepository(db, birthdays: birthdays).account(hanne.id))!.birthday, Birthday.of(29, 2), reason: 'their own account');
    expect((await UserRepository(db).account(hanne.id))!.birthday, isNull, reason: 'a server without birthdays');
  });
}
