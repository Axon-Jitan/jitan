import 'package:flutter/material.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../l10n/terminal_text_keys.dart';
import '../widgets/terminal_button.dart';
import '../widgets/terminal_styles.dart';
import 'project_text.dart';

/// Figma `1747:39`: their projects and Transport as large cards, the one they
/// are on marked. A tap switches.
class ChooseProjectScreen extends StatelessWidget {
  const ChooseProjectScreen({
    super.key,
    required this.result,
    required this.busy,
    required this.failed,
    required this.onChoose,
    required this.onKeep,
  });

  final TerminalScanResult result;
  final bool busy;
  final bool failed;
  final void Function(ActivityKind kind, int? projectId) onChoose;
  final VoidCallback onKeep;

  static const _gap = 32.0;

  Widget _card(
    BuildContext context, {
    required double width,
    required String title,
    required String detail,
    required bool selected,
    required VoidCallback? onTap,
  }) => SizedBox(
    width: width,
    height: 300,
    child: Material(
      color: JitanColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(32),
        side: selected ? const BorderSide(color: JitanColors.ink, width: 3) : BorderSide.none,
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (selected)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  decoration: BoxDecoration(color: JitanColors.ink, borderRadius: BorderRadius.circular(14)),
                  child: Text(context.t(TerminalTextKeys.chooseNow), style: TerminalStyles.tag.copyWith(color: JitanColors.surface)),
                ),
              const Spacer(),
              Text(title, maxLines: 3, overflow: TextOverflow.ellipsis, style: TerminalStyles.cardTitle),
              const SizedBox(height: 10),
              Text(detail, maxLines: 2, overflow: TextOverflow.ellipsis, style: TerminalStyles.rowDetail),
            ],
          ),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final current = result.current;
    final keep = current?.project;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(56, 40, 56, 40),
      child: LayoutBuilder(
        builder: (context, constraints) {
          // Three across, as drawn; a fourth starts the next row.
          final width = ((constraints.maxWidth - 2 * _gap) / 3).floorToDouble();
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(context.t(TerminalTextKeys.chooseTitle), style: TerminalStyles.heading),
              const SizedBox(height: 8),
              if (result.firstName case final name?) Text(name, style: TerminalStyles.hint.copyWith(fontSize: 28)),
              const SizedBox(height: 48),
              Wrap(
                spacing: _gap,
                runSpacing: _gap,
                children: [
                  for (final project in result.projects)
                    _card(
                      context,
                      width: width,
                      title: project.name,
                      detail: ProjectText.detail(context, project),
                      selected: project.id == current?.project?.id && current?.kind != ActivityKind.transport,
                      onTap: busy ? null : () => onChoose(ProjectText.kindOf(project), project.id),
                    ),
                  _card(
                    context,
                    width: width,
                    title: context.t(TerminalTextKeys.transport),
                    detail: context.t(TerminalTextKeys.transportHint),
                    selected: current?.kind == ActivityKind.transport,
                    onTap: busy ? null : () => onChoose(ActivityKind.transport, null),
                  ),
                ],
              ),
              if (failed) ...[
                const SizedBox(height: 20),
                Text(context.t(TerminalTextKeys.chooseFailed), style: TerminalStyles.hint.copyWith(color: JitanColors.warning)),
              ],
              const SizedBox(height: 40),
              TerminalButton(
                label: keep == null
                    ? context.t(TerminalTextKeys.keepCurrent)
                    : context.t(TerminalTextKeys.keepProject, args: {'project': keep.name}),
                onPressed: busy ? null : onKeep,
              ),
            ],
          );
        },
      ),
    );
  }
}
