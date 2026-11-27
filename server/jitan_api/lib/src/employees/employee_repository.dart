import 'package:jitan_models/jitan_models.dart';

import '../database/db_row.dart';
import '../database/like_pattern.dart';
import '../database/sql_in_list.dart';
import '../database/sql_executor.dart';
import 'membership_filters.dart';
import '../database/loose_text.dart';

/// Data access for a company's employees: `tblUser` via `tblUserCompany`,
/// with groups from `tblUserGroup` → `tblGroup`.
///
/// Write methods take the [SqlExecutor] of the caller's transaction.
class EmployeeRepository {
  const EmployeeRepository(this._db);

  final SqlExecutor _db;

  /// Members of [companyId] with `userMFD = 0` (active and inactive),
  /// ordered by last name, first name.
  ///
  /// [nameOrCodeContains] matches first name, last name, "first last" or
  /// employee code; LIKE wildcards in it are matched literally.
  ///
  /// Groups: every active, non-MFD group of the user, by name. No group is
  /// singled out.
  Future<List<EmployeeSummary>> listForCompany(int companyId, {String? nameOrCodeContains}) =>
      _list(_db, [companyId], nameOrCodeContains: nameOrCodeContains);

  /// Members of any of [companyIds], each once, with the companies of
  /// [companyIds] they belong to; otherwise as [listForCompany].
  Future<List<EmployeeSummary>> listForCompanies(List<int> companyIds, {String? nameOrCodeContains}) async =>
      companyIds.isEmpty ? const [] : _list(_db, companyIds, nameOrCodeContains: nameOrCodeContains);

  /// One member of [companyId], or `null`.
  /// Locks [userId]'s `tblUser` row until the transaction ends, so changes
  /// to one user's relationships run one after the other. `false` when the
  /// user does not exist.
  Future<bool> lockUser(SqlExecutor tx, int userId) async =>
      (await tx.query('SELECT userID FROM tblUser WHERE userID = :userId FOR UPDATE', {'userId': userId})).isNotEmpty;

  Future<EmployeeSummary?> findInCompany(SqlExecutor executor, int companyId, int userId) async =>
      (await _list(executor, [companyId], userId: userId)).firstOrNull;

  /// Details of [userId] as a non-MFD member of [companyId], or `null`.
  Future<EmployeeDetails?> findDetails(int companyId, int userId) async {
    final rows = await _db.query(
      'SELECT u.userID, u.userName, u.userSurname, u.userCode, u.userCellphoneNumber, u.userActive, '
      '(u.userPassword IS NOT NULL) AS isActivated, c.companyID, c.companyName '
      'FROM tblUser u '
      'JOIN tblUserCompany uc ON uc.userID = u.userID AND ${MembershipFilters.activeCompany('uc')} '
      'JOIN tblCompany c ON c.companyID = uc.companyID '
      'WHERE uc.companyID = :companyId AND u.userID = :userId AND u.userMFD = 0 AND c.companyMFD = 0',
      {'companyId': companyId, 'userId': userId},
    );
    if (rows.isEmpty) return null;
    final row = rows.single;
    final groups = await _db.query(
      'SELECT g.groupName FROM tblUserGroup ug JOIN tblGroup g ON g.groupID = ug.groupID '
      'WHERE ug.userID = :userId AND ${MembershipFilters.activeGroup('ug')} AND g.groupActive = 1 AND g.groupMFD = 0 '
      'ORDER BY g.groupName, g.groupID',
      {'userId': userId},
    );
    return EmployeeDetails(
      id: row.readInt('userID'),
      companyId: row.readInt('companyID'),
      companyName: row.readString('companyName'),
      firstName: row.readOptionalString('userName'),
      lastName: row.readOptionalString('userSurname'),
      code: row.readString('userCode'),
      groups: [for (final g in groups) g.readString('groupName')],
      phone: row.readOptionalString('userCellphoneNumber'),
      isActive: row.readBool('userActive'),
      isActivated: row.readBool('isActivated'),
    );
  }

  /// The companies [userId] currently belongs to, for checking the right in
  /// each of them (rule §28a.5, review L3).
  Future<List<int>> companyIdsOf(int userId) async => [
    for (final row in await _db.query(
      'SELECT uc.companyID FROM tblUserCompany uc '
      'JOIN tblCompany c ON c.companyID = uc.companyID AND c.companyMFD = 0 '
      'WHERE uc.userID = :u AND ${MembershipFilters.activeCompany('uc')} ORDER BY uc.companyID',
      {'u': userId},
    ))
      row.readInt('companyID'),
  ];

  /// Whether any user, in any company and including MFD users, has [code]
  /// (`tblUser.userCode` is unique across the table).
  /// In a transaction serialized by [EmployeeService.codeLock]: two new
  /// employees whose codes differ only by accents (RENÉ, RENE) can't both pass
  /// at once (review L12); the unique key on `userCode` is accent-sensitive.
  Future<bool> codeExists(SqlExecutor executor, String code) async =>
      (await executor.query('SELECT 1 AS found FROM tblUser WHERE userCode $ignoringCaseAndAccents = :code', {'code': code})).isNotEmpty;

  /// Which of [codes] some user already has, in any company and including
  /// MFD users, as stored, ignoring capitals and accents (CLARIFY-16). Reads through [executor] (a transaction) when
  /// given.
  Future<List<String>> existingCodes(Iterable<String> codes, {SqlExecutor? executor}) async {
    if (codes.isEmpty) return const [];
    final list = SqlInList('c', codes);
    final rows = await (executor ?? _db).query(
      'SELECT userCode FROM tblUser WHERE userCode $ignoringCaseAndAccents IN (${list.placeholders})',
      list.params,
    );
    return [for (final row in rows) row.readString('userCode')];
  }

  /// Inserts an active, non-MFD user and returns its `userID`. No password:
  /// the employee sets it during onboarding (`userPassword IS NULL` until then).
  Future<int> insertUser(
    SqlExecutor tx, {
    required String firstName,
    required String lastName,
    required String code,
    required String personalQrCode,
    required String? phone,
    String? email,
  }) async => (await tx.execute(
    'INSERT INTO tblUser (userName, userSurname, userCode, userQRcode, userCellphoneNumber, userEmail, '
    'userKioskMode, userActive, userMFD) '
    'VALUES (:firstName, :lastName, :code, :qr, :phone, :email, 0, 1, 0)',
    {'firstName': firstName, 'lastName': lastName, 'code': code, 'qr': personalQrCode, 'phone': phone, 'email': email},
  )).lastInsertId;

  /// Switches [userId] on or off (`userActive`): an inactive user stays in
  /// every list as Inactive and is refused at sign-in and at the terminal;
  /// the row and everything that refers to it stay. `false` when it already
  /// was.
  Future<bool> setActive(SqlExecutor tx, int userId, {required bool active}) async =>
      (await tx.execute('UPDATE tblUser SET userActive = :active WHERE userID = :userId AND userActive <> :active AND userMFD = 0', {
        'userId': userId,
        'active': active ? 1 : 0,
      })).affectedRows ==
      1;

  /// Links [userId] to [companyId]; returns the `userCompanyID`.
  Future<int> addToCompany(SqlExecutor tx, int userId, int companyId) async => (await tx.execute(
    'INSERT INTO tblUserCompany (userID, companyID, userCompanyActive, userCompanyMFD) '
    'VALUES (:userId, :companyId, 1, 0)',
    {'userId': userId, 'companyId': companyId},
  )).lastInsertId;

  /// Links [userId] to [groupId]; returns the `userGroupID`.
  Future<int> addToGroup(SqlExecutor tx, int userId, int groupId) async => (await tx.execute(
    'INSERT INTO tblUserGroup (userID, groupID, userGroupActive, userGroupMFD) VALUES (:userId, :groupId, 1, 0)',
    {'userId': userId, 'groupId': groupId},
  )).lastInsertId;

  Future<List<EmployeeSummary>> listUnassigned({String? search}) => _list(_db, const [], nameOrCodeContains: search, unassigned: true);

  Future<EmployeeSummary?> findUnassigned(SqlExecutor tx, int userId) async =>
      (await _list(tx, const [], userId: userId, unassigned: true)).firstOrNull;

  Future<List<EmployeeSummary>> _list(
    SqlExecutor executor,
    List<int> companyIds, {
    String? nameOrCodeContains,
    int? userId,
    bool unassigned = false,
  }) async {
    final companies = companyIds.isEmpty ? null : SqlInList('co', companyIds);
    final searchFilter = nameOrCodeContains == null
        ? ''
        : 'AND (u.userName $ignoringCaseAndAccents LIKE :pattern $likeEscape OR u.userSurname $ignoringCaseAndAccents LIKE :pattern $likeEscape '
              'OR u.userCode $ignoringCaseAndAccents LIKE :pattern $likeEscape '
              "OR CONCAT_WS(' ', u.userName, u.userSurname) $ignoringCaseAndAccents LIKE :pattern $likeEscape) ";
    final userFilter = userId == null ? '' : 'AND u.userID = :userId ';
    // One row per membership; an employee of several listed companies is
    // merged below.
    final membershipSql = unassigned
        ? 'SELECT u.userID, u.userName, u.userSurname, u.userCode, u.userActive, '
              '(u.userPassword IS NOT NULL) AS isActivated, NULL AS companyID '
              'FROM tblUser u WHERE u.userMFD = 0 AND NOT EXISTS ('
              'SELECT 1 FROM tblUserCompany uc JOIN tblCompany c ON c.companyID = uc.companyID '
              'WHERE uc.userID = u.userID AND ${MembershipFilters.activeCompany('uc')} AND c.companyMFD = 0) '
        : 'SELECT u.userID, u.userName, u.userSurname, u.userCode, u.userActive, '
              '(u.userPassword IS NOT NULL) AS isActivated, uc.companyID '
              'FROM tblUser u JOIN tblUserCompany uc ON uc.userID = u.userID AND ${MembershipFilters.activeCompany('uc')} '
              'WHERE uc.companyID IN (${companies!.placeholders}) AND u.userMFD = 0 ';
    final memberships = await executor.query('$membershipSql$searchFilter$userFilter ORDER BY u.userSurname, u.userName, u.userID', {
      if (!unassigned) ...companies!.params,
      if (nameOrCodeContains != null) 'pattern': containsLikePattern(nameOrCodeContains),
      'userId': ?userId,
    });
    if (memberships.isEmpty) return const [];

    final users = SqlInList('listedUser', memberships.map((r) => r.readInt('userID')).toSet().toList());
    final groupRows = await executor.query(
      'SELECT DISTINCT ug.userID, g.groupID, g.groupName FROM tblUserGroup ug '
      'JOIN tblGroup g ON g.groupID = ug.groupID '
      'WHERE ug.userID IN (${users.placeholders}) AND ${MembershipFilters.activeGroup('ug')} '
      'AND g.groupActive = 1 AND g.groupMFD = 0 ORDER BY g.groupName, g.groupID',
      users.params,
    );
    final groupsByUser = <int, List<String>>{};
    for (final row in groupRows) {
      groupsByUser.putIfAbsent(row.readInt('userID'), () => []).add(row.readString('groupName'));
    }

    final companiesByUser = <int, List<int>>{};
    final firstRow = <int, DbRow>{};
    for (final row in memberships) {
      final id = row.readInt('userID');
      firstRow.putIfAbsent(id, () => row);
      final ids = companiesByUser.putIfAbsent(id, () => []);
      if (!unassigned) ids.add(row.readInt('companyID'));
    }
    return [
      for (final MapEntry(key: id, value: row) in firstRow.entries)
        EmployeeSummary(
          id: id,
          firstName: row.readOptionalString('userName'),
          lastName: row.readOptionalString('userSurname'),
          code: row.readString('userCode'),
          groups: groupsByUser[id] ?? const [],
          isActive: row.readBool('userActive'),
          isActivated: row.readBool('isActivated'),
          companyIds: companiesByUser[id]!,
        ),
    ];
  }
}
