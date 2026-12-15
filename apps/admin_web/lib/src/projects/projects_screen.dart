import 'package:flutter/material.dart';
import 'package:jitan_api_client/jitan_api_client.dart';
import 'package:jitan_core/jitan_core.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../groups/group_state_text.dart';
import '../l10n/admin_text_keys.dart';
import '../locations/location_map.dart';
import 'project_dialog.dart';
import 'projects_controller.dart';
import 'projects_table.dart';

/// HR/Admin "Projects" (Figma `HR / Projects V3` `1705:2`, D43, D44):
/// what employees can choose to work on, added by HR until SAP is
/// connected. A row opens the project; nothing yet, no match, loading and
/// error as on the other lists.
class ProjectsScreen extends StatefulWidget {
  const ProjectsScreen({super.key, required this.api, required this.locationsApi, required this.maps, this.clock});

  final ProjectsApi api;

  /// The workshops an internal project can sit at.
  final LocationsApi locationsApi;
  final LocationMaps? maps;
  final DateTime Function()? clock;

  @override
  State<ProjectsScreen> createState() => _ProjectsScreenState();
}

class _ProjectsScreenState extends State<ProjectsScreen> {
  late final _controller = ProjectsController(widget.api)..load();

  DateTime get _now => (widget.clock ?? DateTime.now)();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// The pop-up says what was saved itself; the list reloads after.
  Future<void> _open([ProjectSummary? project]) async {
    final changed = await showProjectDialog(
      context,
      api: widget.api,
      locationsApi: widget.locationsApi,
      maps: widget.maps,
      projectId: project?.id,
    );
    if (changed) await _controller.load();
  }

  bool get _hasRecords => switch (_controller.state) {
    ProjectsLoaded(:final projects) => projects.isNotEmpty,
    _ => false,
  };

  @override
  Widget build(BuildContext context) => JitanListPage(
    top: ListenableBuilder(
      listenable: _controller,
      builder: (context, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // With projects to show, the toolbar says it all: the counts are on the tabs, Add is beside them.
          JitanPageHeader(
            title: context.t(AdminTextKeys.projectsTitle),
            subtitle: _hasRecords ? null : context.t(AdminTextKeys.projectsSubtitle),
          ),
          if (_hasRecords) ...[const SizedBox(height: 24), _toolbar(context), const SizedBox(height: 16)],
        ],
      ),
    ),
    list: [ListenableBuilder(listenable: _controller, builder: (context, _) => _content(context))],
  );

  /// One line, all one height (Figma `1705:2`), as on Companies: at the left
  /// what is shown, plain tabs with their counts; at the right search and
  /// Add. Narrower, the tabs go above the other two.
  Widget _toolbar(BuildContext context) {
    final state = _controller.state;
    final projects = state is ProjectsLoaded ? state.projects : const <ProjectSummary>[];
    final active = projects.where((project) => project.isActive).length;
    final search = JitanSearchField(
      clearTooltip: context.t(CommonTextKeys.searchClear),
      outlined: true,
      leadingIcon: true,
      height: JitanDimensions.controlHeight,
      hintText: context.t(AdminTextKeys.projectsSearch),
      onChanged: _controller.updateSearch,
    );
    final tabs = JitanTextTabs<ProjectStatusFilter?>(
      options: [
        (null, context.t(AdminTextKeys.projectsFilterAll)),
        (ProjectStatusFilter.active, context.t(CommonTextKeys.statusActive)),
        (ProjectStatusFilter.inactive, context.t(CommonTextKeys.statusInactive)),
      ],
      counts: {
        null: projects.length,
        ProjectStatusFilter.active: active,
        ProjectStatusFilter.inactive: projects.length - active,
      },
      height: JitanDimensions.controlHeight,
      value: _controller.status,
      onChanged: _controller.updateStatus,
    );
    final add = JitanPrimaryButton(
      label: context.t(AdminTextKeys.projectAdd),
      icon: Icons.add,
      height: JitanDimensions.controlHeight,
      onPressed: _open,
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
    ProjectsLoading() => _line(GroupStateText(context.t(AdminTextKeys.projectsLoading))),
    ProjectsFailed() => _line(GroupStateText(context.t(AdminTextKeys.projectsLoadFailed), onRetry: _controller.load)),
    ProjectsLoaded(projects: []) => SliverToBoxAdapter(
      child: JitanEmptyPage(
        title: context.t(AdminTextKeys.projectsEmptyTitle),
        message: context.t(AdminTextKeys.projectsEmpty),
        actionLabel: context.t(AdminTextKeys.projectAdd),
        onAction: _open,
      ),
    ),
    ProjectsLoaded() => switch (_controller.visible) {
      [] => SliverToBoxAdapter(child: _nothingShown(context)),
      final projects => ProjectsTable(projects: projects, now: _now, onOpen: _open),
    },
  };

  /// Nothing to show, said for what HR did: a search or a status.
  Widget _nothingShown(BuildContext context) {
    final (title, message) = switch ((_controller.search, _controller.status)) {
      ('', ProjectStatusFilter.inactive) => (
        AdminTextKeys.projectsNoInactiveTitle,
        AdminTextKeys.projectsNoInactiveText,
      ),
      ('', ProjectStatusFilter.active) => (AdminTextKeys.projectsNoActiveTitle, AdminTextKeys.projectsNoActiveText),
      _ => (AdminTextKeys.projectsNoMatchTitle, AdminTextKeys.projectsNoMatch),
    };
    return JitanNoResults(title: context.t(title), message: context.t(message));
  }

  static Widget _line(Widget child) => SliverToBoxAdapter(
    child: Padding(padding: const EdgeInsets.only(top: 4), child: child),
  );
}
