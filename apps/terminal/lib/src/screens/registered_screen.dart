import 'package:flutter/material.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../l10n/terminal_text_keys.dart';
import '../widgets/terminal_button.dart';
import '../widgets/terminal_styles.dart';
import 'result_screen.dart';
import 'project_text.dart';

/// Checked in (Figma `1754:29`), checked out and the same scan again: the
/// screen goes dark, and goes back to the camera by itself, so there is no
/// Done. Checking in also says which project they are on.
class RegisteredScreen extends StatelessWidget {
  const RegisteredScreen({
    super.key,
    required this.result,
    required this.hour,
    required this.onChange,
    this.returnsIn,
  });

  final TerminalScanResult result;

  /// The tablet's hour, for the greeting.
  final int hour;
  final VoidCallback onChange;

  /// How long the result stays before the camera is back; `null` once a
  /// touch stopped the countdown.
  final Duration? returnsIn;

  String _greeting(BuildContext context) {
    final part = hour < 12
        ? TerminalTextKeys.morning
        : hour < 18
        ? TerminalTextKeys.afternoon
        : TerminalTextKeys.evening;
    final name = result.firstName;
    return name == null ? context.t(TerminalTextKeys.hello) : context.t(part, args: {'name': name});
  }

  /// The project they are on with Change, or "No project yet" with Choose.
  Widget _project(BuildContext context, MyProject? project) => Row(
    spacing: 24,
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 6,
          children: [
            if (project != null)
              Text(
                context.t(TerminalTextKeys.workingOn),
                style: TerminalStyles.hint.copyWith(color: JitanColors.surface.withValues(alpha: 0.65)),
              ),
            Text(
              project?.name ?? context.t(TerminalTextKeys.noProject),
              overflow: TextOverflow.ellipsis,
              style: TerminalStyles.resultProject.copyWith(color: JitanColors.surface),
            ),
            if (project != null)
              Text(
                ProjectText.detail(context, project),
                overflow: TextOverflow.ellipsis,
                style: TerminalStyles.hint.copyWith(fontSize: 26, color: JitanColors.surface.withValues(alpha: 0.72)),
              ),
          ],
        ),
      ),
      TerminalButton(
        kind: TerminalButtonKind.onDark,
        label: context.t(project == null ? TerminalTextKeys.choose : TerminalTextKeys.change),
        onPressed: onChange,
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final name = result.firstName;
    final project = result.current?.project;
    final time = result.timeLocal;
    return switch (result.outcome) {
      TerminalScanOutcome.checkedIn => ResultScreen(
        returnsIn: returnsIn,
        label: context.t(TerminalTextKeys.checkedIn),
        time: time,
        title: _greeting(context),
        // Nothing to choose where projects aren't used at all.
        below: project != null || result.projects.isNotEmpty || result.canChoose ? _project(context, project) : null,
      ),
      TerminalScanOutcome.checkedOut => ResultScreen(
        returnsIn: returnsIn,
        label: context.t(TerminalTextKeys.checkedOut),
        time: time,
        title: name == null ? context.t(TerminalTextKeys.goodbye) : context.t(TerminalTextKeys.goodbyeName, args: {'name': name}),
      ),
      // The question has its own screen; were it here, it would say they are in.
      TerminalScanOutcome.alreadyCheckedIn || TerminalScanOutcome.checkOutOrProject => ResultScreen(
        returnsIn: returnsIn,
        label: context.t(TerminalTextKeys.alreadyInEarlier),
        time: time,
        title: context.t(TerminalTextKeys.alreadyIn),
      ),
      TerminalScanOutcome.alreadyCheckedOut => ResultScreen(
        returnsIn: returnsIn,
        label: context.t(TerminalTextKeys.alreadyOutEarlier),
        time: time,
        title: context.t(TerminalTextKeys.alreadyOut),
      ),
    };
  }
}
