import 'package:flutter/material.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../l10n/employee_text_keys.dart';
import 'activity_controller.dart';
import 'activity_text.dart';
import 'switch_page.dart';
import 'switch_row.dart';
import 'switch_saver.dart';

/// Search all projects (Figma `1848:112`): every active project (D44), found
/// by SAP number or name, the typed letters bold. A tap on one switches;
/// pops `true` once it is saved.
class SearchProjectsScreen extends StatefulWidget {
  const SearchProjectsScreen({super.key, required this.controller, required this.saver});

  final ActivityController controller;
  final SwitchSaver saver;

  @override
  State<SearchProjectsScreen> createState() => _SearchProjectsScreenState();
}

class _SearchProjectsScreenState extends State<SearchProjectsScreen> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _choose(MyProject project) async {
    if (await widget.saver.toProject(project) && mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.saver,
    builder: (context, _) {
      final activity = widget.controller.activity;
      // The day done: nothing runs, so no project is "Now" (Figma `1904:4`).
      final current = widget.saver.startFirst != null ? null : activity.current;
      final onProject = current?.kind == ActivityKind.transport ? null : current?.project?.id;
      final words = _search.text.trim().toLowerCase();
      // The SAP number is the start of the name, so one search finds both.
      final matching = [
        for (final project in activity.projects)
          if (project.name.toLowerCase().contains(words)) project,
      ];
      final saving = widget.saver.saving;
      OutlineInputBorder border(Color color) =>
          OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: color));
      return SwitchPage(
        title: context.t(EmployeeTextKeys.activitySearchAll),
        failed: widget.saver.failed,
        children: [
          if (activity.projects.isEmpty)
            Text(context.t(EmployeeTextKeys.activityNoProjects), style: JitanMobileTextStyles.pageSubtitle)
          else ...[
            TextField(
              controller: _search,
              autofocus: true,
              enabled: !widget.saver.busy,
              onChanged: (_) => setState(() {}),
              textInputAction: TextInputAction.search,
              style: JitanMobileTextStyles.rowText.copyWith(height: 20 / 15),
              cursorColor: JitanColors.ink,
              decoration: InputDecoration(
                hintText: context.t(EmployeeTextKeys.activitySearchProjects),
                hintStyle: JitanMobileTextStyles.rowText.copyWith(height: 20 / 15, color: JitanColors.inkMuted),
                filled: true,
                fillColor: JitanColors.surface,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
                enabledBorder: border(JitanColors.inputBorder),
                disabledBorder: border(JitanColors.inputBorder),
                focusedBorder: border(JitanColors.ink),
              ),
            ),
            const SizedBox(height: 16),
            if (matching.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  context.t(EmployeeTextKeys.activityNoMatch, args: {'search': _search.text.trim()}),
                  style: JitanMobileTextStyles.pageSubtitle,
                ),
              ),
            SwitchRows(
              children: [
                for (final project in matching)
                  SwitchRow(
                    title: project.name,
                    detail: ActivityText.project(context, project),
                    bold: words.isEmpty ? null : words,
                    trailing: saving == project.id
                        ? SwitchRowMark.saving(context.t(EmployeeTextKeys.activitySaving))
                        : project.id == onProject
                        ? SwitchRowMark.now(context.t(EmployeeTextKeys.activityNow))
                        : null,
                    dimmed: saving != null && saving != project.id,
                    onTap: widget.saver.busy || project.id == onProject ? null : () => _choose(project),
                  ),
              ],
            ),
          ],
        ],
      );
    },
  );
}
