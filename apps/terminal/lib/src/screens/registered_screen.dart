import 'package:flutter/material.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../l10n/terminal_text_keys.dart';
import '../widgets/terminal_button.dart';
import '../widgets/terminal_styles.dart';
import 'message_screen.dart';
import 'project_text.dart';

/// Figma `1747:17` Checked in (`1751:2` with no project yet), `1749:16` Checked out and `1749:38` Already
/// checked in: the screen goes dark, and goes back to the camera by itself, so
/// there is no Done.
class RegisteredScreen extends StatelessWidget {
  const RegisteredScreen({
    super.key,
    required this.result,
    required this.hour,
    required this.onChange,
    required this.returnsIn,
  });

  final TerminalScanResult result;

  /// The tablet's hour, for the greeting.
  final int hour;
  final VoidCallback onChange;

  /// How long the result stays before the camera is back.
  final Duration returnsIn;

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
  Widget _band(BuildContext context, MyProject? project) => Container(
    width: 760,
    padding: const EdgeInsets.fromLTRB(36, 24, 24, 24),
    decoration: BoxDecoration(color: JitanColors.surface.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(28)),
    child: Row(
      spacing: 24,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 4,
            children: [
              Text(
                project?.name ?? context.t(TerminalTextKeys.noProject),
                overflow: TextOverflow.ellipsis,
                style: TerminalStyles.rowTitle.copyWith(color: JitanColors.surface),
              ),
              if (project != null)
                Text(
                  ProjectText.detail(context, project),
                  overflow: TextOverflow.ellipsis,
                  style: TerminalStyles.rowDetail.copyWith(color: JitanColors.surface.withValues(alpha: 0.78)),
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
    ),
  );

  @override
  Widget build(BuildContext context) {
    final time = {'time': result.timeLocal};
    final name = result.firstName;
    final project = result.current?.project;
    return switch (result.outcome) {
      TerminalScanOutcome.checkedIn => MessageScreen(
        tone: MessageTone.result,
        returnsIn: returnsIn,
        title: _greeting(context),
        text: context.t(TerminalTextKeys.checkedInAt, args: time),
        below: [
          // Nothing to choose where projects aren't used at all.
          if (project != null || result.projects.isNotEmpty || result.canChoose) ...[
            const SizedBox(height: 56),
            _band(context, project),
          ],
        ],
      ),
      TerminalScanOutcome.checkedOut => MessageScreen(
        tone: MessageTone.result,
        returnsIn: returnsIn,
        title: name == null ? context.t(TerminalTextKeys.goodbye) : context.t(TerminalTextKeys.goodbyeName, args: {'name': name}),
        text: context.t(TerminalTextKeys.checkedOutAt, args: time),
      ),
      TerminalScanOutcome.alreadyCheckedIn => MessageScreen(
        tone: MessageTone.result,
        returnsIn: returnsIn,
        title: context.t(TerminalTextKeys.alreadyIn),
        text: context.t(TerminalTextKeys.alreadyInSince, args: time),
      ),
      TerminalScanOutcome.alreadyCheckedOut => MessageScreen(
        tone: MessageTone.result,
        returnsIn: returnsIn,
        title: context.t(TerminalTextKeys.alreadyOut),
        text: context.t(TerminalTextKeys.alreadyOutAt, args: time),
      ),
    };
  }
}
