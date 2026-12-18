import 'package:flutter/material.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../l10n/terminal_text_keys.dart';
import '../widgets/dashed_outline.dart';
import '../widgets/terminal_button.dart';
import '../widgets/terminal_styles.dart';
import 'project_text.dart';

/// Figma `1751:24`: their recent projects, Transport and "Another project" as
/// large cards, the one they are on marked. A tap switches.
class ChooseProjectScreen extends StatelessWidget {
  const ChooseProjectScreen({
    super.key,
    required this.result,
    required this.busy,
    required this.failed,
    required this.onChoose,
    required this.onKeep,
    required this.onOther,
    this.onStop,
  });

  final TerminalScanResult result;
  final bool busy;
  final bool failed;
  final void Function(ActivityKind kind, int? projectId) onChoose;
  final VoidCallback onKeep;

  /// "Another project": the search of every active project.
  final VoidCallback onOther;

  /// "Stop working on it": still checked in, on no project. Only offered
  /// while they are on one.
  final VoidCallback? onStop;

  /// Their most recent projects; the others are found by searching.
  static const recentShown = 5;
  static const _gap = 24.0;

  Widget _card(
    BuildContext context, {
    required double width,
    required String title,
    required String detail,
    required bool selected,
    required VoidCallback? onTap,
    bool other = false,
  }) => SizedBox(
    width: width,
    height: 190,
    child: Material(
      // "Another project" is a different kind of choice: an outline, no card.
      color: other ? Colors.transparent : JitanColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(28),
        side: selected ? const BorderSide(color: JitanColors.ink, width: 3) : BorderSide.none,
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: _outlined(
          other,
          Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (selected)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
                  decoration: BoxDecoration(color: JitanColors.ink, borderRadius: BorderRadius.circular(12)),
                  child: Text(context.t(TerminalTextKeys.chooseNow), style: TerminalStyles.tag.copyWith(color: JitanColors.surface)),
                ),
              const Spacer(),
              Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: TerminalStyles.cardTitle),
              const SizedBox(height: 8),
              // The tag takes a line of the card it is on.
              Text(detail, maxLines: selected ? 1 : 2, overflow: TextOverflow.ellipsis, style: TerminalStyles.cardDetail),
            ],
          ),
        ),
        ),
      ),
    ),
  );

  /// "Another project": a dashed outline, no card.
  static Widget _outlined(bool other, Widget child) =>
      other ? DashedOutline(color: const Color(0xFFD9D6CF), child: child) : child;

  @override
  Widget build(BuildContext context) {
    final current = result.current;
    final keep = current?.project;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(56, 28, 56, 40),
      child: LayoutBuilder(
        builder: (context, constraints) {
          // Four across, so their recent projects, Transport and "Another
          // project" fit in two rows without scrolling.
          final width = ((constraints.maxWidth - 3 * _gap) / 4).floorToDouble();
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(context.t(TerminalTextKeys.chooseTitle), style: TerminalStyles.heading),
              const SizedBox(height: 8),
              if (result.firstName case final name?) Text(name, style: TerminalStyles.hint.copyWith(fontSize: 28)),
              const SizedBox(height: 32),
              Wrap(
                spacing: _gap,
                runSpacing: _gap,
                children: [
                  for (final project in result.projects.take(recentShown))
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
                  if (result.canChoose)
                    _card(
                      context,
                      width: width,
                      title: context.t(TerminalTextKeys.chooseAnother),
                      detail: context.t(TerminalTextKeys.chooseAnotherHint),
                      selected: false,
                      other: true,
                      onTap: busy ? null : onOther,
                    ),
                ],
              ),
              if (failed) ...[
                const SizedBox(height: 20),
                Text(context.t(TerminalTextKeys.chooseFailed), style: TerminalStyles.hint.copyWith(color: JitanColors.warning)),
              ],
              const SizedBox(height: 36),
              Wrap(
                spacing: 16,
                runSpacing: 16,
                children: [
                  TerminalButton(
                    label: keep == null
                        ? context.t(TerminalTextKeys.keepCurrent)
                        : context.t(TerminalTextKeys.keepProject, args: {'project': keep.name}),
                    onPressed: busy ? null : onKeep,
                  ),
                  if (keep != null && onStop != null)
                    TerminalButton(label: context.t(TerminalTextKeys.stopProject), onPressed: busy ? null : onStop),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}
