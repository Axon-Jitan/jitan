import 'package:flutter/material.dart';
import 'package:jitan_api_client/jitan_api_client.dart';
import 'package:jitan_core/jitan_core.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../common/api_failure_text.dart';
import '../l10n/admin_text_keys.dart';
import '../schedules/schedule_dialog.dart';
import '../schedules/schedule_kind.dart';
import '../schedules/schedule_summary_text.dart';
import 'add_employees_dialog.dart';
import 'choose_hours_source_dialog.dart';
import 'deactivate_group_dialog.dart';
import 'group_hours_tab.dart';
import 'group_member_hours.dart';
import 'group_members_list.dart';
import 'group_panel_controller.dart';
import 'group_state_text.dart';
import 'remove_member_dialog.dart';
import 'remove_schedule_dialog.dart';
import 'rename_group_dialog.dart';

/// Opens [group] in the side panel, over the Groups list. [onChanged] is
/// called after every change the server confirmed, so the list behind it
/// follows.
Future<void> showGroupPanel(
  BuildContext context, {
  required GroupOverview group,
  required GroupManagementApi groupsApi,
  required GroupMembersApi membersApi,
  required SchedulesApi schedulesApi,
  required ScheduleSourceApi scheduleSourceApi,
  required VoidCallback onChanged,
}) => showJitanSidePanel<void>(
  context,
  builder: (_) => GroupPanel(
    group: group,
    groupsApi: groupsApi,
    membersApi: membersApi,
    schedulesApi: schedulesApi,
    scheduleSourceApi: scheduleSourceApi,
    onChanged: onChanged,
  ),
);

/// One group, in the side panel (Figma `HR / Groups V5 — a group in the
/// panel`: Employees `1740:2`, Work hours `1741:52`), opened from its row on
/// the Groups list (product owner, 2026-12-16: a panel, not a page of its
/// own). Two tabs: the employees from every company, which open first, and
/// the work hours and break, the one place they are set, changed and
/// removed. Only the exceptions are said on an employee's line: one in
/// several groups without hours ("Choose their hours", chosen here), and one
/// who works another group's hours. Deactivate and Rename are at the bottom;
/// an inactive group says so and offers Reactivate.
class GroupPanel extends StatefulWidget {
  const GroupPanel({
    super.key,
    required this.group,
    required this.groupsApi,
    required this.membersApi,
    required this.schedulesApi,
    required this.scheduleSourceApi,
    required this.onChanged,
  });

  /// The group as the list knows it: its name is shown while the rest loads.
  final GroupOverview group;
  final GroupManagementApi groupsApi;
  final GroupMembersApi membersApi;
  final SchedulesApi schedulesApi;
  final ScheduleSourceApi scheduleSourceApi;
  final VoidCallback onChanged;

  @override
  State<GroupPanel> createState() => _GroupPanelState();
}

enum _Tab { employees, hours }

class _GroupPanelState extends State<GroupPanel> {
  late final GroupPanelController _controller = GroupPanelController(
    groupId: widget.group.id,
    groupsApi: widget.groupsApi,
    membersApi: widget.membersApi,
    schedulesApi: widget.schedulesApi,
  )..load();

  _Tab _tab = _Tab.employees;

  /// After a change the server confirmed: this panel and the list behind it.
  Future<void> _reload() async {
    widget.onChanged();
    await _controller.load();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _say(String text, {bool failed = false}) => showJitanToast(context, text, failed: failed);

  Future<void> _rename(GroupOverview group) async {
    final renamed = await showRenameGroupDialog(context, groupsApi: widget.groupsApi, group: group);
    if (renamed == null || !mounted) return;
    _say(context.t(AdminTextKeys.groupsRenamed, args: {'group': renamed.name}));
    await _reload();
  }

  Future<void> _deactivate(GroupOverview group) async {
    final done = await showDeactivateGroupDialog(context, groupsApi: widget.groupsApi, group: group);
    if (done == null || !mounted) return;
    _say(context.t(AdminTextKeys.groupsDeactivated, args: {'group': done.name}));
    await _reload();
  }

  Future<void> _reactivate(GroupOverview group) async {
    try {
      final done = await widget.groupsApi.reactivate(group.id);
      if (!mounted) return;
      _say(context.t(AdminTextKeys.groupsReactivated, args: {'group': done.name}));
      await _reload();
    } on ApiClientException catch (failure) {
      if (mounted) _say(context.t(failureTextKeysFor(failure).message), failed: true);
    }
  }

  Future<void> _addEmployees(GroupOverview group) async {
    final loaded = _controller.state;
    final members = await showAddEmployeesDialog(
      context,
      membersApi: widget.membersApi,
      group: group,
      groupHasHours: loaded is GroupPanelLoaded && loaded.schedule?.status == GroupScheduleStatus.configured,
    );
    if (members == null || !mounted) return;
    _say(context.t(AdminTextKeys.groupsMembersAdded, args: {'group': group.name}));
    await _reload();
  }

  Future<void> _remove(GroupOverview group, GroupMember member) async {
    final done = await showRemoveMemberDialog(context, controller: _controller, group: group, member: member);
    if (done) widget.onChanged();
    if (done && mounted) _say(context.t(AdminTextKeys.groupsMemberRemoved, args: {'name': member.displayName, 'group': group.name}));
  }

  Future<void> _setHours(GroupPanelLoaded loaded) async {
    final schedule = loaded.schedule;
    final hasOne = schedule != null && schedule.variants.isNotEmpty;
    final saved = await showScheduleDialog(
      context,
      api: widget.schedulesApi,
      groups: loaded.schedules,
      group: hasOne ? schedule : null,
      groupId: hasOne ? null : loaded.group.id,
      fromGroupPage: true,
    );
    if (saved == null || !mounted) return;
    _say(context.t(AdminTextKeys.scheduleSaved, args: {'group': saved.group.name}));
    await _reload();
  }

  /// Asks first; the toast follows the server's answer, never before it.
  Future<void> _removeSchedule(GroupOverview group, ScheduleKind kind) async {
    final sure = await confirmScheduleRemove(context, groupName: group.name, kind: kind);
    if (!sure || !mounted) return;
    final failure = await _controller.removeSchedule(kind);
    if (!mounted) return;
    if (failure == null) {
      widget.onChanged();
      final done = kind == ScheduleKind.workHours ? AdminTextKeys.scheduleRemovedHours : AdminTextKeys.scheduleRemovedBreak;
      _say(context.t(done, args: {'group': group.name}));
    } else {
      _say(context.t(AdminTextKeys.scheduleChangeFailed), failed: true);
    }
  }

  /// "Choose their hours": which group [member]'s hours come from.
  Future<void> _choose(GroupOverview group, GroupMember member) async {
    final chosen = await showChooseHoursSourceDialog(
      context,
      api: widget.scheduleSourceApi,
      member: member,
      suggestedGroupId: group.id,
      hoursOf: (groupId) {
        final loaded = _controller.state;
        if (loaded is! GroupPanelLoaded) return null;
        final variant = configuredVariant(loaded.schedules.where((s) => s.group.id == groupId).firstOrNull);
        return variant == null ? null : workHoursDaysSummary(TranslationScope.of(context), variant);
      },
    );
    if (chosen == null || !mounted) return;
    _say(context.t(AdminTextKeys.groupDetailChooseSaved, args: {'name': member.displayName, 'group': chosen.name}));
    await _reload();
  }

  void _close() => Navigator.of(context).pop();

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _controller,
    builder: (context, _) => switch (_controller.state) {
      GroupPanelLoading() => JitanSidePanel(
        title: widget.group.name,
        onClose: _close,
        body: GroupStateText(context.t(AdminTextKeys.groupPageLoading)),
      ),
      GroupPanelFailed() => JitanSidePanel(
        title: widget.group.name,
        onClose: _close,
        body: GroupStateText(context.t(AdminTextKeys.groupPageLoadFailed), onRetry: _controller.load),
      ),
      final GroupPanelLoaded loaded => _panel(context, loaded),
    },
  );

  Widget _panel(BuildContext context, GroupPanelLoaded loaded) {
    final group = loaded.group;
    final members = loaded.members;
    final hasHours = configuredVariant(loaded.schedule) != null;
    final needChoice = [
      for (final m in members)
        if (GroupMemberHours.of(m, group.id, groupHasHours: hasHours) == GroupMemberHours.needsChoice) m,
    ];
    final status = context.t(group.isActive ? CommonTextKeys.statusActive : CommonTextKeys.statusInactive);
    // "Active · 21 employees · 1 to look at": the last part only when HR must act.
    final line = context.t(
      AdminTextKeys.groupDetailStatusLine,
      args: {
        'status': status,
        'people': members.isEmpty
            ? context.t(AdminTextKeys.groupDetailNoEmployees)
            : context.tPlural(AdminTextKeys.groupDetailEmployeeCount, members.length),
      },
    );
    final subtitle = needChoice.isEmpty || !group.isActive
        ? line
        : context.t(AdminTextKeys.groupDetailToLookAt, args: {'line': line, 'n': needChoice.length});
    return JitanSidePanel(
      title: group.name,
      subtitle: subtitle,
      onClose: _close,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!group.isActive) ...[_note(context, context.t(AdminTextKeys.groupDetailInactiveText)), const SizedBox(height: 16)],
          Align(
            alignment: Alignment.centerLeft,
            child: JitanTextTabs<_Tab>(
              options: [
                (_Tab.employees, context.t(AdminTextKeys.groupDetailEmployees)),
                (_Tab.hours, context.t(AdminTextKeys.groupDetailTabHours)),
              ],
              counts: {_Tab.employees: members.length},
              value: _tab,
              onChanged: (tab) => setState(() => _tab = tab),
            ),
          ),
          const SizedBox(height: 16),
          switch (_tab) {
            _Tab.employees => GroupMembersList(
              groupId: group.id,
              members: members,
              groupHasHours: hasHours,
              onAdd: group.isActive ? () => _addEmployees(group) : null,
              onRemove: (member) => _remove(group, member),
              onChoose: (member) => _choose(group, member),
            ),
            _Tab.hours => GroupHoursTab(
              schedule: loaded.schedule,
              hasMembers: members.isNotEmpty,
              onEdit: group.isActive ? () => _setHours(loaded) : null,
              onRemove: group.isActive ? (kind) => _removeSchedule(group, kind) : null,
            ),
          },
        ],
      ),
      footer: const Divider(height: 1, thickness: 1, color: JitanColors.inputBorder),
      leadingActions: [
        if (group.isActive)
          TextButton(
            onPressed: () => _deactivate(group),
            style: TextButton.styleFrom(
              foregroundColor: JitanColors.errorStrong,
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
              minimumSize: Size.zero,
            ),
            child: Text(
              context.t(AdminTextKeys.groupPageDeactivate),
              style: JitanTextStyles.tableCellStrong.copyWith(color: JitanColors.errorStrong),
            ),
          ),
      ],
      actions: [
        if (group.isActive)
          JitanSecondaryButton(label: context.t(AdminTextKeys.groupPageRename), onPressed: () => _rename(group))
        else
          JitanPrimaryButton(label: context.t(AdminTextKeys.groupPageReactivate), onPressed: () => _reactivate(group)),
      ],
    );
  }

  /// The grey note of an inactive group.
  Widget _note(BuildContext context, String text) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
    decoration: BoxDecoration(color: JitanColors.noteSurface, borderRadius: BorderRadius.circular(12)),
    child: Text(text, style: JitanTextStyles.tableCell.copyWith(color: JitanColors.ink)),
  );
}
