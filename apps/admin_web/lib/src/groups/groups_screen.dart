import 'package:flutter/material.dart';
import 'package:jitan_api_client/jitan_api_client.dart';
import 'package:jitan_core/jitan_core.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../l10n/admin_text_keys.dart';
import 'create_group_dialog.dart';
import 'group_panel.dart';
import 'group_state_text.dart';
import 'groups_controller.dart';
import 'groups_table.dart';

/// HR/Admin "Groups" (Figma `HR / Groups V2`: page `1554:2`, no match
/// `1558:2`, nothing yet `1558:104`, loading `1558:209`, error `1558:309`).
/// A row opens the group in the side panel (`1740:2`), where its employees
/// and work hours are and where it is renamed and deactivated.
/// Groups are shared by all companies, so this page is not company-scoped.
class GroupsScreen extends StatefulWidget {
  const GroupsScreen({
    super.key,
    required this.groupsApi,
    required this.membersApi,
    required this.schedulesApi,
    required this.scheduleSourceApi,
  });

  final GroupManagementApi groupsApi;
  final GroupMembersApi membersApi;
  final SchedulesApi schedulesApi;
  final ScheduleSourceApi scheduleSourceApi;

  @override
  State<GroupsScreen> createState() => _GroupsScreenState();
}

class _GroupsScreenState extends State<GroupsScreen> {
  late final GroupsController _controller = GroupsController(
    groupsApi: widget.groupsApi,
    schedulesApi: widget.schedulesApi,
  )..load();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// The group's panel; what changes in it shows in the list behind it.
  void _open(GroupOverview group) => showGroupPanel(
    context,
    group: group,
    groupsApi: widget.groupsApi,
    membersApi: widget.membersApi,
    schedulesApi: widget.schedulesApi,
    scheduleSourceApi: widget.scheduleSourceApi,
    onChanged: _controller.load,
  );

  Future<void> _create() async {
    final created = await showCreateGroupDialog(
      context,
      groupsApi: widget.groupsApi,
      membersApi: widget.membersApi,
      schedulesApi: widget.schedulesApi,
    );
    if (created == null || !mounted) return;
    // Back on the list with the new group in it (product owner, 2026-10-22);
    // its row opens the group's panel.
    showJitanToast(context, context.t(AdminTextKeys.groupsCreated, args: {'group': created.name}));
    await _controller.load();
  }

  bool get _isEmpty => switch (_controller.state) {
    GroupsLoaded(groups: []) => true,
    _ => false,
  };

  @override
  Widget build(BuildContext context) => JitanListPage(
    top: ListenableBuilder(
      listenable: _controller,
      builder: (context, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // With groups to show, the toolbar says it all: the counts are on the tabs, Add is beside them.
          JitanPageHeader(
            title: context.t(AdminTextKeys.groupsTitle),
            subtitle: _isEmpty ? context.t(AdminTextKeys.groupsSubtitle) : null,
          ),
          if (!_isEmpty) ...[const SizedBox(height: 24), _toolbar(context), const SizedBox(height: 16)],
        ],
      ),
    ),
    list: [ListenableBuilder(listenable: _controller, builder: (context, _) => _content(context))],
  );

  /// One line, all one height (Figma `1685:2`), as on Companies: at the left
  /// what is shown, plain tabs with their counts; at the right search and Add.
  /// Narrower, the tabs go above the other two.
  Widget _toolbar(BuildContext context) {
    final state = _controller.state;
    final groups = state is GroupsLoaded ? state.groups : const <GroupOverview>[];
    final active = groups.where((group) => group.isActive).length;
    final search = JitanSearchField(
      clearTooltip: context.t(CommonTextKeys.searchClear),
      outlined: true,
      leadingIcon: true,
      height: JitanDimensions.controlHeight,
      hintText: context.t(AdminTextKeys.groupsSearch),
      onChanged: _controller.updateSearch,
    );
    final tabs = JitanTextTabs<GroupStatusFilter?>(
      options: [
        (null, context.t(AdminTextKeys.groupsFilterAll)),
        (GroupStatusFilter.active, context.t(CommonTextKeys.statusActive)),
        (GroupStatusFilter.inactive, context.t(CommonTextKeys.statusInactive)),
      ],
      counts: state is! GroupsLoaded
          ? null
          : {null: groups.length, GroupStatusFilter.active: active, GroupStatusFilter.inactive: groups.length - active},
      height: JitanDimensions.controlHeight,
      value: _controller.status,
      onChanged: _controller.updateStatus,
    );
    final add = JitanPrimaryButton(
      label: context.t(AdminTextKeys.groupsAdd),
      icon: Icons.add,
      height: JitanDimensions.controlHeight,
      onPressed: _create,
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < JitanDimensions.phoneBreakpoint) {
          return Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 12, children: [tabs, search, add]);
        }
        if (constraints.maxWidth < _oneLineFrom) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 12,
            children: [
              tabs,
              Row(
                spacing: 12,
                children: [
                  Expanded(child: search),
                  add,
                ],
              ),
            ],
          );
        }
        return Row(
          spacing: 12,
          children: [
            Expanded(
              child: Align(alignment: Alignment.centerLeft, child: tabs),
            ),
            SizedBox(width: 260, child: search),
            add,
          ],
        );
      },
    );
  }

  /// From this width the tabs, the search and Add fit on one line.
  static const _oneLineFrom = 860.0;

  Widget _content(BuildContext context) => switch (_controller.state) {
    GroupsLoading() => _line(GroupStateText(context.t(AdminTextKeys.groupsLoading))),
    GroupsFailed() => _line(GroupStateText(context.t(AdminTextKeys.groupsLoadFailed), onRetry: _controller.load)),
    GroupsLoaded(groups: []) => SliverToBoxAdapter(
      child: JitanEmptyPage(
        title: context.t(AdminTextKeys.groupsEmptyTitle),
        message: context.t(AdminTextKeys.groupsEmptyMessage),
        actionLabel: context.t(AdminTextKeys.groupsAdd),
        onAction: _create,
      ),
    ),
    GroupsLoaded(:final schedules) => switch (_controller.visibleGroups) {
      [] => SliverToBoxAdapter(child: _nothingShown(context)),
      final groups => GroupsTable(groups: groups, schedules: schedules, onOpen: _open),
    },
  };

  /// Nothing to show, said for what HR did: a search or a status (`1558:2`).
  Widget _nothingShown(BuildContext context) {
    final (title, message) = switch ((_controller.search, _controller.status)) {
      ('', GroupStatusFilter.inactive) => (AdminTextKeys.groupsNoInactiveTitle, AdminTextKeys.groupsNoInactiveText),
      ('', GroupStatusFilter.active) => (AdminTextKeys.groupsNoActiveTitle, AdminTextKeys.groupsNoActiveText),
      _ => (AdminTextKeys.groupsNoMatchTitle, AdminTextKeys.groupsNoMatchMessage),
    };
    return JitanNoResults(title: context.t(title), message: context.t(message));
  }

  static Widget _line(Widget child) => SliverToBoxAdapter(
    child: Padding(padding: const EdgeInsets.only(top: 4), child: child),
  );
}
