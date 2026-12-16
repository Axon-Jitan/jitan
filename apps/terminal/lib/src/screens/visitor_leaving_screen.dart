import 'package:flutter/material.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../l10n/terminal_text_keys.dart';
import '../widgets/terminal_button.dart';
import '../widgets/terminal_field.dart';
import '../widgets/terminal_styles.dart';

/// Figma `1757:92`: a visitor who leaves types the phone number they gave,
/// and checks out of the visit it finds. Nobody else's visit is shown.
class VisitorLeavingScreen extends StatefulWidget {
  const VisitorLeavingScreen({
    super.key,
    required this.matches,
    required this.failed,
    required this.busy,
    required this.onPhone,
    required this.onCheckOut,
    required this.onBack,
  });

  /// `null` until a whole phone number was looked up.
  final List<TabletVisit>? matches;
  final bool failed;
  final bool busy;
  final ValueChanged<String> onPhone;
  final void Function(TabletVisit visit, String phone) onCheckOut;
  final VoidCallback onBack;

  @override
  State<VisitorLeavingScreen> createState() => _VisitorLeavingScreenState();
}

class _VisitorLeavingScreenState extends State<VisitorLeavingScreen> {
  final _phone = TextEditingController();

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  Widget _visit(BuildContext context, TabletVisit visit) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: Container(
      padding: const EdgeInsets.fromLTRB(40, 28, 40, 28),
      decoration: BoxDecoration(color: JitanColors.surface, borderRadius: BorderRadius.circular(28)),
      child: Row(
        spacing: 24,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 8,
              children: [
                Text(
                  visit.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TerminalStyles.rowTitle.copyWith(fontSize: 36),
                ),
                Text(
                  context.t(TerminalTextKeys.visitorHereSince, args: {'host': visit.host, 'time': visit.timeLocal}),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TerminalStyles.hint,
                ),
              ],
            ),
          ),
          TerminalButton(
            kind: TerminalButtonKind.primary,
            label: context.t(TerminalTextKeys.visitorCheckOut),
            onPressed: widget.busy ? null : () => widget.onCheckOut(visit, _phone.text),
          ),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final matches = widget.matches;
    final keyboard = MediaQuery.viewInsetsOf(context).bottom > 0;
    final note = widget.failed
        ? TerminalTextKeys.findFailed
        : matches != null && matches.isEmpty
        ? TerminalTextKeys.visitorNoVisit
        : null;
    return Padding(
      padding: EdgeInsets.fromLTRB(56, keyboard ? 12 : 28, 56, keyboard ? 16 : 40),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!keyboard) ...[
            Text(context.t(TerminalTextKeys.visitorLeavingTitle), style: TerminalStyles.heading),
            const SizedBox(height: 8),
            Text(context.t(TerminalTextKeys.visitorLeavingText), style: TerminalStyles.hint.copyWith(fontSize: 26)),
            const SizedBox(height: 32),
          ],
          FractionallySizedBox(
            widthFactor: 0.49,
            alignment: Alignment.centerLeft,
            child: TerminalField(
              label: context.t(TerminalTextKeys.visitorPhone),
              controller: _phone,
              maxLength: VisitRules.maxPhoneLength,
              phone: true,
              autofocus: true,
              last: true,
              error: note == null ? null : context.t(note),
              onChanged: widget.onPhone,
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              child: Column(children: [for (final visit in matches ?? const <TabletVisit>[]) _visit(context, visit)]),
            ),
          ),
          const SizedBox(height: 16),
          TerminalButton(label: context.t(TerminalTextKeys.back), onPressed: widget.busy ? null : widget.onBack),
        ],
      ),
    );
  }
}
