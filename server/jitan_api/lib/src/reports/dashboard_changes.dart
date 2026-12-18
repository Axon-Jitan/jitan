import 'package:jitan_models/jitan_models.dart';

import '../audit/audit_event.dart';
import '../audit/audit_history_repository.dart';

/// The Dashboard's Recent changes (Figma V11): what HR and Admin changed
/// last, one line per action. Pure: the events come from
/// [AuditHistoryRepository], the viewer's companies from the caller.
abstract final class DashboardChanges {
  /// What Recent changes shows, most telling first. One action can write
  /// several events (adding an employee also adds their company and
  /// groups); of the events one person wrote in the same second about the
  /// same employee or thing, only the first of this list becomes a line.
  /// What employees, tablets and Jitan itself write is left out (product
  /// owner, 2026-12-17: "By HR and Admin").
  static final kinds = [
    for (final type in const [
      AuditEventType.employeeCreated,
      AuditEventType.employeeDeactivated,
      AuditEventType.employeeReactivated,
      AuditEventType.accountAccessReset,
      AuditEventType.timeCorrectionApproved,
      AuditEventType.timeCorrectionRejected,
      AuditEventType.timeCorrected,
      AuditEventType.timeMarkedNonWork,
      AuditEventType.companyAssigned,
      AuditEventType.companyRemoved,
      AuditEventType.groupAssigned,
      AuditEventType.groupRemoved,
      AuditEventType.scheduleSourceChanged,
      AuditEventType.scheduleCreated,
      AuditEventType.groupCreated,
      AuditEventType.groupRenamed,
      AuditEventType.groupDeactivated,
      AuditEventType.groupReactivated,
      AuditEventType.companyCreated,
      AuditEventType.companyRenamed,
      AuditEventType.companyDeactivated,
      AuditEventType.companyReactivated,
      AuditEventType.locationCreated,
      AuditEventType.locationChanged,
      AuditEventType.locationDeactivated,
      AuditEventType.locationReactivated,
      AuditEventType.projectCreated,
      AuditEventType.projectChanged,
      AuditEventType.terminalCreated,
      AuditEventType.terminalChanged,
      AuditEventType.terminalPaired,
      AuditEventType.terminalDeactivated,
      AuditEventType.terminalReactivated,
      AuditEventType.terminalRemoved,
    ])
      type.typeName,
  ];

  /// How far back Recent changes looks.
  static const lookBackDays = 62;

  /// The events read to find [Dashboard.changesShown] lines: a save of a
  /// group's schedule writes one event per schedule row.
  static const readAtMost = 400;

  /// The newest lines of [rows] (newest first) the viewer may see:
  /// [visible] says whether one event is about a company of theirs.
  /// [local] turns a UTC moment into workplace time.
  static List<DashboardChange> of(
    List<AuditHistoryRow> rows, {
    required bool Function(AuditHistoryRow row) visible,
    required DateTime Function(DateTime utc) local,
    int shown = Dashboard.changesShown,
  }) {
    final rank = {for (final (i, kind) in kinds.indexed) kind: i};
    // One action: same person, same second, same employee or thing.
    final actions = <String, AuditHistoryRow>{};
    for (final row in rows) {
      final kindRank = rank[row.kind];
      if (kindRank == null || row.actorId == null || !visible(row)) continue;
      final second = row.at.toUtc().millisecondsSinceEpoch ~/ 1000;
      final key = '${row.actorId}|$second|${_subject(row)}';
      final kept = actions[key];
      if (kept == null || kindRank < rank[kept.kind]!) actions[key] = row;
    }
    final lines = <DashboardChange>[];
    AuditHistoryRow? previous;
    for (final row in actions.values) {
      // A save that took longer than a second still says it once.
      if (previous != null &&
          previous.actorId == row.actorId &&
          previous.kind == row.kind &&
          _subject(previous) == _subject(row)) {
        continue;
      }
      previous = row;
      final at = local(row.at);
      lines.add(
        DashboardChange(
          kind: row.kind,
          actor: _firstNameOr(row.actorFirstName, row.actorCode),
          date: DateTime.utc(at.year, at.month, at.day),
          time: '${at.hour.toString().padLeft(2, '0')}:${at.minute.toString().padLeft(2, '0')}',
          person: row.targetId == null ? null : _nameOf(row),
          name: row.groupName ?? row.companyName ?? row.addressName ?? row.deviceName,
        ),
      );
      if (lines.length == shown) break;
    }
    return lines;
  }

  /// What an event is about: its employee, or else the thing it names.
  static String _subject(AuditHistoryRow row) => row.targetId != null
      ? 'u${row.targetId}'
      : 'n${row.groupName ?? row.companyName ?? row.addressName ?? row.deviceName ?? ''}';

  static String _firstNameOr(String? firstName, String? code) {
    final name = firstName?.trim() ?? '';
    return name.isNotEmpty ? name : (code ?? '');
  }

  /// "Ole Berg", or the code without a name.
  static String _nameOf(AuditHistoryRow row) {
    final names = [row.targetFirstName, row.targetLastName].whereType<String>().map((n) => n.trim()).where((n) => n.isNotEmpty);
    return names.isEmpty ? (row.targetCode ?? '') : names.join(' ');
  }
}
