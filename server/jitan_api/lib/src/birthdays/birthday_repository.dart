import 'package:jitan_models/jitan_models.dart';

import '../database/sql_executor.dart';

/// Birthdays: day and month of birth, never the year.
///
/// PROPOSAL (ERD_GAPS GAP-17): `tblUser.userBirthDay` and
/// `tblUser.userBirthMonth` exist only in the local database
/// (`dev/local-db/proposals/birthdays.sql`); this is used only with
/// `JITAN_DEV_BIRTHDAYS=true`, which production refuses. Personal data: never
/// logged. Every value is a bound parameter; writes run in the caller's
/// transaction.
class BirthdayRepository {
  const BirthdayRepository(this._db);

  final SqlExecutor _db;

  /// Sets [userId]'s birthday.
  Future<void> set(SqlExecutor tx, int userId, Birthday birthday) async => tx.execute(
    'UPDATE tblUser SET userBirthDay = :day, userBirthMonth = :month WHERE userID = :userId',
    {'userId': userId, 'day': birthday.day, 'month': birthday.month},
  );

  /// [userId]'s birthday; `null` when none was entered.
  Future<Birthday?> of(int userId) async => (await ofUsers([userId]))[userId];

  /// The birthdays of [userIds] that have one.
  Future<Map<int, Birthday>> ofUsers(Iterable<int> userIds) async {
    final ids = userIds.toSet().toList();
    if (ids.isEmpty) return const {};
    final placeholders = [for (var i = 0; i < ids.length; i++) ':u$i'].join(', ');
    final rows = await _db.query(
      'SELECT userID, userBirthDay, userBirthMonth FROM tblUser '
      'WHERE userID IN ($placeholders) AND userBirthDay IS NOT NULL AND userBirthMonth IS NOT NULL',
      {for (final (i, id) in ids.indexed) 'u$i': id},
    );
    return {
      for (final row in rows) row.readInt('userID'): ?Birthday.of(row.readInt('userBirthDay'), row.readInt('userBirthMonth')),
    };
  }
}
