import 'package:flutter/material.dart';
import 'package:jitan_api_client/jitan_api_client.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../common/api_failure_text.dart';
import '../l10n/admin_text_keys.dart';
import '../locations/location_map.dart';
import '../locations/locations_table.dart';
import 'project_workshop_map.dart';

/// Opens [project] to look at.
Future<void> showProjectDialog(
  BuildContext context, {
  required ProjectsApi api,
  required LocationsApi locationsApi,
  required LocationMaps? maps,
  required ProjectSummary project,
}) => showJitanSidePanel<void>(
  context,
  builder: (_) => ProjectDialog(api: api, locationsApi: locationsApi, maps: maps, project: project),
);

/// A project, to look at (Figma `HR / Projects V5 — a project, view only`
/// `1733:195`). Projects come from SAP and nothing about them is changed in
/// Jitan (product owner, 2026-12-16): the place on the map, its pin and area
/// as they are, then what the project holds as plain lines, and Close.
class ProjectDialog extends StatefulWidget {
  const ProjectDialog({super.key, required this.api, required this.locationsApi, required this.maps, required this.project});

  final ProjectsApi api;

  /// The workshops, to show the one an internal project is at.
  final LocationsApi locationsApi;
  final LocationMaps? maps;

  /// The project as the list has it: its name is the title while it loads.
  final ProjectSummary project;

  @override
  State<ProjectDialog> createState() => _ProjectDialogState();
}

class _ProjectDialogState extends State<ProjectDialog> {
  static const _mapHeight = 244.0;
  static const _mapRadius = 16.0;

  ProjectDetails? _details;

  /// The workshop of an internal project, when it can still be told.
  Location? _workshop;
  ApiClientException? _failure;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final details = await widget.api.find(widget.project.id);
      final workshopId = details.workshopId;
      final workshop = workshopId == null
          ? null
          : (await widget.locationsApi.list()).where((l) => l.id == workshopId).firstOrNull;
      if (!mounted) return;
      setState(() {
        _details = details;
        _workshop = workshop;
      });
    } on ApiClientException catch (e) {
      if (mounted) setState(() => _failure = e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final summary = _details?.summary ?? widget.project;
    final kind = context.t(summary.isClientSite ? AdminTextKeys.projectKindClient : AdminTextKeys.projectKindWorkshop);
    return JitanSidePanel(
      title: summary.fullName,
      subtitle: context.t(
        summary.isActive ? AdminTextKeys.projectStatusActiveLine : AdminTextKeys.projectStatusInactiveLine,
        args: {'kind': kind},
      ),
      onClose: () => Navigator.of(context).pop(),
      body: switch ((_details, _failure)) {
        (final details?, _) => _body(context, details),
        (_, final failure?) => Builder(
          builder: (context) {
            final keys = failureTextKeysFor(failure);
            return JitanInlineError(title: context.t(keys.title), message: context.t(keys.message));
          },
        ),
        _ => JitanLoadingState(label: context.t(AdminTextKeys.projectsLoading)),
      },
      footer: const Divider(height: 1, thickness: 1, color: JitanColors.inputBorder),
      actions: [
        JitanSecondaryButton(label: context.t(AdminTextKeys.projectClose), onPressed: () => Navigator.of(context).pop()),
      ],
    );
  }

  Widget _body(BuildContext context, ProjectDetails details) {
    final site = details.site;
    final place = site ?? _workshop;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(_mapRadius),
          child: SizedBox(
            height: _mapHeight,
            child: ProjectWorkshopMap(workshop: place, maps: widget.maps, showName: site == null),
          ),
        ),
        const SizedBox(height: 20),
        JitanFactList(
          facts: [
            (context.t(AdminTextKeys.projectSapNumber), details.summary.sapNumber),
            (context.t(AdminTextKeys.projectName), details.summary.name),
            if (site != null) ...[
              (context.t(AdminTextKeys.locationsColumnAddress), LocationsTable.address(site)),
              (
                context.t(AdminTextKeys.locationArea),
                context.t(AdminTextKeys.locationAreaValue, args: {'meters': site.radiusMeters}),
              ),
            ] else if (_workshop case final workshop?)
              (context.t(AdminTextKeys.projectWorkshop), workshop.name),
          ],
        ),
        const SizedBox(height: 16),
        Text(
          context.t(AdminTextKeys.projectFromSap),
          style: JitanTextStyles.stateMessage.copyWith(fontSize: 13),
        ),
      ],
    );
  }
}
