import 'package:flutter/material.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../l10n/terminal_text_keys.dart';
import '../widgets/terminal_styles.dart';

/// A later scan the same day (Figma `1805:2`, `1806:2`, product owner
/// 2026-12-18): "Check out, or change project?", as two large answers.
/// Nothing was registered: without an answer they stay checked in.
class CheckOutOrProjectScreen extends StatelessWidget {
  const CheckOutOrProjectScreen({
    super.key,
    required this.result,
    required this.scannedAt,
    required this.busy,
    required this.onCheckOut,
    required this.onProject,
  });

  final TerminalScanResult result;

  /// When the QR was read: the moment a check-out would register.
  final DateTime scannedAt;
  final bool busy;
  final VoidCallback onCheckOut;
  final VoidCallback onProject;

  static const _gap = 24.0;

  static String _clock(DateTime at) {
    final local = at.toLocal();
    return '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
  }

  Widget _answer({required String title, required String detail, required VoidCallback? onTap}) => SizedBox(
    height: 300,
    child: Material(
      color: JitanColors.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(32, 32, 32, 36),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TerminalStyles.answer),
              const SizedBox(height: 12),
              Text(detail, maxLines: 2, overflow: TextOverflow.ellipsis, style: TerminalStyles.answerDetail),
            ],
          ),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final project = result.current?.project;
    final since = result.current?.since;
    final what = project != null && since != null
        ? context.t(TerminalTextKeys.askOnProject, args: {'project': project.name, 'time': _clock(since)})
        : context.t(TerminalTextKeys.askNoProject, args: {'time': result.timeLocal});
    final checkOut = _answer(
      title: context.t(TerminalTextKeys.askCheckOut),
      detail: context.t(TerminalTextKeys.askItIs, args: {'time': _clock(scannedAt)}),
      onTap: busy ? null : onCheckOut,
    );
    final change = _answer(
      title: context.t(project == null ? TerminalTextKeys.askChoose : TerminalTextKeys.askChange),
      detail: project == null
          ? context.t(TerminalTextKeys.askChooseHint)
          : context.t(TerminalTextKeys.askChangeHint, args: {'project': project.name}),
      onTap: busy ? null : onProject,
    );
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(56, 28, 56, 40),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.t(project == null ? TerminalTextKeys.askChooseTitle : TerminalTextKeys.askChangeTitle),
            style: TerminalStyles.heading,
          ),
          const SizedBox(height: 8),
          Text(
            switch (result.firstName) {
              final name? => context.t(TerminalTextKeys.askWho, args: {'name': name, 'what': what}),
              null => what,
            },
            style: TerminalStyles.hint.copyWith(fontSize: 28),
          ),
          const SizedBox(height: 32),
          LayoutBuilder(
            builder: (context, constraints) => constraints.maxWidth < 2 * 360 + _gap
                ? Column(children: [checkOut, const SizedBox(height: _gap), change])
                : Row(
                    children: [
                      Expanded(child: checkOut),
                      const SizedBox(width: _gap),
                      Expanded(child: change),
                    ],
                  ),
          ),
          const SizedBox(height: 40),
          Text(context.t(TerminalTextKeys.askStay), style: TerminalStyles.hint.copyWith(fontSize: 28)),
        ],
      ),
    );
  }
}
