import 'package:jitan_api/src/audit/audit_history_repository.dart';
import 'package:jitan_api/src/reports/dashboard_changes.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:test/test.dart';

var _id = 0;

AuditHistoryRow _row(
  String kind,
  DateTime at, {
  int? actor = 1,
  String? actorName = 'Hanne',
  int? target,
  String? first,
  String? last,
  int? company,
  String? group,
  String? companyName,
  String? address,
  String? device,
}) => (
  id: ++_id,
  at: at,
  kind: kind,
  actorId: actor,
  actorFirstName: actorName,
  actorCode: 'HR$actor',
  targetId: target,
  targetFirstName: first,
  targetLastName: last,
  targetCode: target == null ? null : 'E$target',
  companyId: company,
  groupName: group,
  companyName: companyName,
  addressName: address,
  deviceName: device,
);

DateTime _t(int day, int hour, int minute, [int second = 0]) => DateTime.utc(2026, 12, day, hour, minute, second);

List<DashboardChange> _of(List<AuditHistoryRow> rows, {bool Function(AuditHistoryRow)? visible}) =>
    DashboardChanges.of(rows, visible: visible ?? (_) => true, local: (utc) => utc.add(const Duration(hours: 1)));

void main() {
  test('one line per action: adding an employee is said once, not with their company and group', () {
    final at = _t(17, 6, 58);
    final lines = _of([
      _row('employee.group.assigned', at, target: 5, first: 'Ole', last: 'Berg', group: 'Blue collar'),
      _row('employee.company.assigned', at, target: 5, first: 'Ole', last: 'Berg', company: 7, companyName: 'Almeco'),
      _row('employee.created', at, target: 5, first: 'Ole', last: 'Berg', company: 7, companyName: 'Almeco'),
    ]);
    expect(lines, hasLength(1));
    expect((lines.single.kind, lines.single.actor, lines.single.person), ('employee.created', 'Hanne', 'Ole Berg'));
    // Workplace time.
    expect((lines.single.date, lines.single.time), (DateTime.utc(2026, 12, 17), '07:58'));
  });

  test('a schedule saved row by row, over more than a second, is one line naming the group', () {
    final lines = _of([
      for (var second = 0; second < 4; second++) _row('schedule.created', _t(11, 10, 0, second), group: 'Blue collar'),
    ]);
    expect([for (final l in lines) (l.kind, l.name)], [('schedule.created', 'Blue collar')]);
  });

  test('newest first, at most five, and only what HR and Admin did', () {
    final lines = _of([
      for (var i = 0; i < 8; i++) _row('project.created', _t(17, 12 - i, 0), address: 'Project $i'),
      _row('time.registered', _t(17, 13, 0), target: 5),
    ]);
    expect([for (final l in lines) l.name], ['Project 0', 'Project 1', 'Project 2', 'Project 3', 'Project 4']);
  });

  test('left out: events without a person who did them, and those the viewer may not see', () {
    final lines = _of(
      [
        _row('group.created', _t(17, 9, 0), actor: null, group: 'Night'),
        _row('employee.deactivated', _t(17, 8, 0), target: 6, first: 'Mia', last: 'Holm'),
        _row('employee.deactivated', _t(17, 7, 0), target: 9, first: 'Other', last: 'Company'),
      ],
      visible: (row) => row.targetId != 9,
    );
    expect([for (final l in lines) l.person], ['Mia Holm']);
  });

  test('a person without a name is said by their code', () {
    final lines = _of([_row('employee.access.reset', _t(17, 9, 0), actorName: ' ', target: 5)]);
    expect((lines.single.actor, lines.single.person), ('HR1', 'E5'));
  });

  test('every kind is an event Jitan writes, each once', () {
    expect(DashboardChanges.kinds.toSet(), hasLength(DashboardChanges.kinds.length));
    expect(DashboardChanges.kinds, isNot(contains('time.registered')));
  });
}
