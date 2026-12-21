import 'package:flutter/material.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../l10n/employee_text_keys.dart';
import '../widgets/phone_widgets.dart';
import 'activity_controller.dart';
import 'activity_text.dart';
import 'search_projects_screen.dart';
import 'switch_page.dart';
import 'switch_row.dart';
import 'switch_saver.dart';

/// Switch (product owner, 2026-12-19; Figma `1848:2`): "What are you working
/// on?" with the choices first. One tap on a recent project or Transport
/// switches and goes back to Home; the workday goes on. Jitan works out
/// what the project means for the time ([SwitchKind]), so nothing more is
/// asked. Every other project is on Search all projects.
class SwitchActivityScreen extends StatefulWidget {
  const SwitchActivityScreen({super.key, required this.controller, this.placeNow, this.startFirst});

  final ActivityController controller;

  /// The location the phone is in now, when it knows.
  final Future<int?> Function()? placeNow;

  /// The day is done (Figma `1904:4`): choosing a project starts it again
  /// first. Nothing runs, so nothing is "Now", and there is no Transport or
  /// No project to choose.
  final Future<bool> Function()? startFirst;

  @override
  State<SwitchActivityScreen> createState() => _SwitchActivityScreenState();
}

class _SwitchActivityScreenState extends State<SwitchActivityScreen> {
  late final _saver = SwitchSaver(widget.controller, placeNow: widget.placeNow, startFirst: widget.startFirst);

  @override
  void dispose() {
    _saver.dispose();
    super.dispose();
  }

  Future<void> _project(MyProject project) async {
    if (await _saver.toProject(project) && mounted) Navigator.of(context).pop();
  }

  Future<void> _noProject() async {
    if (await _saver.toNoProject() && mounted) Navigator.of(context).pop();
  }

  Future<void> _transport() async {
    if (await _saver.toTransport() && mounted) Navigator.of(context).pop();
  }

  Future<void> _search() async {
    final switched = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => SearchProjectsScreen(controller: widget.controller, saver: _saver)),
    );
    if ((switched ?? false) && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _saver,
    builder: (context, _) {
      final activity = widget.controller.activity;
      final restarting = widget.startFirst != null;
      final current = restarting ? null : activity.current;
      final travelling = current?.kind == ActivityKind.transport;
      final recent = [
        for (final p in activity.projects)
          if (p.isRecent) p,
      ];
      final saving = _saver.saving;
      Widget? mark(Object row, {required bool now}) => saving == row
          ? SwitchRowMark.saving(context.t(EmployeeTextKeys.activitySaving))
          : now
          ? SwitchRowMark.now(context.t(EmployeeTextKeys.activityNow))
          : null;
      bool dimmed(Object row) => saving != null && saving != row;
      return SwitchPage(
        title: context.t(EmployeeTextKeys.activitySwitchTitle),
        failed: _saver.failed,
        children: [
          if (recent.isNotEmpty) ...[
            SwitchPage.label(context.t(EmployeeTextKeys.activityRecent)),
            SwitchRows(
              children: [
                for (final project in recent)
                  SwitchRow(
                    title: project.name,
                    detail: ActivityText.project(context, project),
                    trailing: mark(project.id, now: !travelling && project.id == current?.project?.id),
                    dimmed: dimmed(project.id),
                    // What they are on already is not a switch.
                    onTap: _saver.busy || (!travelling && project.id == current?.project?.id) ? null : () => _project(project),
                  ),
              ],
            ),
            const SizedBox(height: 24),
          ],
          SwitchPage.label(context.t(EmployeeTextKeys.activitySomethingElse)),
          SwitchRows(
            children: [
              // Done with the project, not the day (Figma `1906:4`).
              if (current?.project != null && !travelling)
                SwitchRow(
                  title: context.t(EmployeeTextKeys.activityNoProject),
                  detail: context.t(EmployeeTextKeys.activityDoneWithProject),
                  trailing: mark(SwitchSaver.noProject, now: false),
                  dimmed: dimmed(SwitchSaver.noProject),
                  onTap: _saver.busy ? null : _noProject,
                ),
              if (!restarting)
                SwitchRow(
                  title: context.t(EmployeeTextKeys.activityTransport),
                  strong: false,
                  trailing: mark(SwitchSaver.transport, now: travelling),
                  dimmed: dimmed(SwitchSaver.transport),
                  onTap: _saver.busy || travelling ? null : _transport,
                ),
              SwitchRow(
                title: context.t(EmployeeTextKeys.activitySearchAll),
                strong: false,
                trailing: const PhoneChevron(),
                dimmed: saving != null,
                onTap: _saver.busy ? null : _search,
              ),
            ],
          ),
        ],
      );
    },
  );
}
