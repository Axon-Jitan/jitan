import 'package:flutter/material.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../l10n/terminal_text_keys.dart';
import '../widgets/terminal_button.dart';
import '../widgets/terminal_styles.dart';
import 'project_text.dart';

/// Figma `1751:71`, "Another project": every active project, found by part of
/// its number or name. A tap switches. The matches stay in the upper half, so
/// the tablet's keyboard doesn't cover them.
class FindProjectScreen extends StatefulWidget {
  const FindProjectScreen({
    super.key,
    required this.matches,
    required this.failed,
    required this.busy,
    required this.onSearch,
    required this.onChoose,
    required this.onBack,
  });

  /// `null` while the first ones are on their way.
  final List<MyProject>? matches;
  final bool failed;
  final bool busy;
  final ValueChanged<String> onSearch;
  final void Function(ActivityKind kind, int projectId) onChoose;
  final VoidCallback onBack;

  @override
  State<FindProjectScreen> createState() => _FindProjectScreenState();
}

class _FindProjectScreenState extends State<FindProjectScreen> {
  final _search = TextEditingController();

  static const _gap = 24.0;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  OutlineInputBorder get _border => OutlineInputBorder(
    borderRadius: BorderRadius.circular(24),
    borderSide: const BorderSide(color: JitanColors.ink, width: 2),
  );

  Widget _row(BuildContext context, MyProject project, double width) => SizedBox(
    width: width,
    child: Material(
      color: JitanColors.surface,
      borderRadius: BorderRadius.circular(24),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: widget.busy ? null : () => widget.onChoose(ProjectText.kindOf(project), project.id),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(28, 20, 28, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 4,
            children: [
              Text(project.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: TerminalStyles.rowTitle),
              Text(
                ProjectText.detail(context, project),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TerminalStyles.rowDetail,
              ),
            ],
          ),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final matches = widget.matches ?? const <MyProject>[];
    final keyboard = MediaQuery.viewInsetsOf(context).bottom > 0;
    final (note, warn) = widget.failed
        ? (TerminalTextKeys.findFailed, true)
        : widget.matches != null && matches.isEmpty
        ? (TerminalTextKeys.findNone, false)
        : (TerminalTextKeys.findHint, false);
    return Padding(
      padding: EdgeInsets.fromLTRB(56, keyboard ? 12 : 28, 56, keyboard ? 16 : 40),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // With the keyboard up, the room goes to the matches.
          if (!keyboard) ...[
            Text(context.t(TerminalTextKeys.chooseAnother), style: TerminalStyles.heading),
            const SizedBox(height: 24),
          ],
          TextField(
            controller: _search,
            autofocus: true,
            autocorrect: false,
            enableSuggestions: false,
            textInputAction: TextInputAction.search,
            maxLength: TerminalProjectsRequest.maxSearchLength,
            onChanged: widget.onSearch,
            cursorColor: JitanColors.ink,
            style: TerminalStyles.lead,
            decoration: InputDecoration(
              filled: true,
              fillColor: JitanColors.surface,
              counterText: '',
              contentPadding: const EdgeInsets.symmetric(horizontal: 32, vertical: 22),
              border: _border,
              enabledBorder: _border,
              focusedBorder: _border,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            context.t(note),
            style: TerminalStyles.rowDetail.copyWith(color: warn ? JitanColors.warning : JitanColors.inkMuted),
          ),
          const SizedBox(height: 20),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final width = ((constraints.maxWidth - _gap) / 2).floorToDouble();
                return SingleChildScrollView(
                  child: Wrap(
                    spacing: _gap,
                    runSpacing: _gap,
                    children: [for (final project in matches) _row(context, project, width)],
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 16),
          TerminalButton(label: context.t(TerminalTextKeys.back), onPressed: widget.busy ? null : widget.onBack),
        ],
      ),
    );
  }
}
