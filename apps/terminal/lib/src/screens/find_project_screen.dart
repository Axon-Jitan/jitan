import 'package:flutter/material.dart';
import 'package:jitan_core/jitan_core.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../l10n/terminal_text_keys.dart';
import '../widgets/terminal_styles.dart';
import 'choose_project_screen.dart';
import 'project_text.dart';

/// "Search all projects" (Figma `1824:155`, `1824:188`): every active
/// project, found by part of its number or name. An ordinary field at the
/// top with Cancel, and the matches two across under it, so eight show above
/// the tablet's keyboard. The typed letters are bold. A tap switches.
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

  static const _between = 56.0;
  static const _rowHeight = 76.0;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  OutlineInputBorder get _border => OutlineInputBorder(
    borderRadius: BorderRadius.circular(20),
    borderSide: const BorderSide(color: JitanColors.ink, width: 2),
  );

  /// [name] with every typed word in bold, wherever it is.
  TextSpan _marked(String name) {
    final words = _search.text.toLowerCase().split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
    final lower = name.toLowerCase();
    // Lower-casing can change a name's length; then nothing is marked.
    if (lower.length != name.length) return TextSpan(text: name);
    final bold = List.filled(name.length, false);
    for (final word in words) {
      for (var at = lower.indexOf(word); at >= 0; at = lower.indexOf(word, at + word.length)) {
        bold.fillRange(at, at + word.length, true);
      }
    }
    final spans = <TextSpan>[];
    for (var start = 0; start < name.length;) {
      var end = start + 1;
      while (end < name.length && bold[end] == bold[start]) {
        end++;
      }
      spans.add(
        TextSpan(
          text: name.substring(start, end),
          style: bold[start] ? const TextStyle(fontWeight: FontWeight.w600) : null,
        ),
      );
      start = end;
    }
    return TextSpan(children: spans);
  }

  Widget _row(BuildContext context, MyProject project) => SizedBox(
    height: _rowHeight,
    child: InkWell(
      onTap: widget.busy ? null : () => widget.onChoose(ProjectText.kindOf(project), project.id),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 2,
        children: [
          Text.rich(_marked(project.name), maxLines: 1, overflow: TextOverflow.ellipsis, style: TerminalStyles.foundTitle),
          Text(
            ProjectText.detail(context, project),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TerminalStyles.foundDetail,
          ),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final matches = widget.matches ?? const <MyProject>[];
    final note = widget.failed
        ? TerminalTextKeys.findFailed
        : widget.matches != null && matches.isEmpty
        ? TerminalTextKeys.findNone
        : null;
    return Padding(
      padding: const EdgeInsets.fromLTRB(56, 34, 56, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _search,
                  autofocus: true,
                  autocorrect: false,
                  enableSuggestions: false,
                  textInputAction: TextInputAction.search,
                  maxLength: TerminalProjectsRequest.maxSearchLength,
                  // The matches are marked again with every letter.
                  onChanged: (text) {
                    setState(() {});
                    widget.onSearch(text);
                  },
                  cursorColor: JitanColors.ink,
                  style: TerminalStyles.searchText,
                  decoration: InputDecoration(
                    filled: true,
                    fillColor: JitanColors.surface,
                    counterText: '',
                    hintText: context.t(TerminalTextKeys.findHint),
                    hintStyle: TerminalStyles.searchText.copyWith(color: JitanColors.inkMuted),
                    prefixIcon: const Padding(
                      padding: EdgeInsets.only(left: 24, right: 12),
                      child: Icon(Icons.search, size: 30, color: JitanColors.inkMuted),
                    ),
                    prefixIconConstraints: const BoxConstraints(minHeight: 76),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
                    border: _border,
                    enabledBorder: _border,
                    focusedBorder: _border,
                  ),
                ),
              ),
              const SizedBox(width: 24),
              TextButton(
                onPressed: widget.busy ? null : widget.onBack,
                style: TextButton.styleFrom(
                  foregroundColor: JitanColors.ink,
                  minimumSize: const Size(104, 76),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                  textStyle: TerminalStyles.button,
                ),
                child: Text(context.t(CommonTextKeys.cancel)),
              ),
            ],
          ),
          const SizedBox(height: 24),
          if (note != null)
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: Text(
                context.t(note),
                style: TerminalStyles.foundTitle.copyWith(color: widget.failed ? JitanColors.warning : JitanColors.inkMuted),
              ),
            ),
          Expanded(
            child: AnimatedOpacity(
              duration: const Duration(milliseconds: 150),
              opacity: widget.busy ? 0.4 : 1,
              child: ListView.separated(
                padding: const EdgeInsets.only(bottom: 16),
                itemCount: (matches.length / 2).ceil(),
                separatorBuilder: (_, _) => const Divider(height: 1, thickness: 1, color: ChooseProjectScreen.hairline),
                itemBuilder: (context, row) => Row(
                  children: [
                    Expanded(child: _row(context, matches[2 * row])),
                    const SizedBox(width: _between),
                    Expanded(child: 2 * row + 1 < matches.length ? _row(context, matches[2 * row + 1]) : const SizedBox()),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
