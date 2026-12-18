import 'package:flutter/material.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../l10n/terminal_text_keys.dart';
import '../widgets/terminal_button.dart';
import '../widgets/terminal_styles.dart';
import '../widgets/time_left.dart';
import 'project_text.dart';

/// "What are you working on?" (Figma `1824:3`, product owner 2026-12-18).
/// They came to switch, so the choices are the screen: one large tile each,
/// their most recent projects first, then Transport, then "No project" while
/// they are on one. What they are on is one line under the question. The
/// search and leaving it as it is wait at the bottom.
class ChooseProjectScreen extends StatefulWidget {
  const ChooseProjectScreen({
    super.key,
    required this.result,
    required this.busy,
    required this.failed,
    required this.onChoose,
    required this.onKeep,
    required this.onOther,
    this.onStop,
    this.returnsIn,
  });

  final TerminalScanResult result;
  final bool busy;
  final bool failed;
  final void Function(ActivityKind kind, int? projectId) onChoose;
  final VoidCallback onKeep;

  /// "Search all projects": every active project.
  final VoidCallback onOther;

  /// "No project": still checked in, on none. Only offered while they are on
  /// one.
  final VoidCallback? onStop;

  /// How long the question waits untouched; the line along the bottom edge.
  final Duration? returnsIn;

  /// Their most recent projects; the others are found by searching.
  static const recentShown = 5;

  static const hairline = Color(0xFFE4E1DA);

  @override
  State<ChooseProjectScreen> createState() => _ChooseProjectScreenState();
}

class _ChooseProjectScreenState extends State<ChooseProjectScreen> {
  static const _across = 3;
  static const _gap = 24.0;
  static const _tallest = 204.0;
  static const _transport = 'transport';
  static const _none = 'none';

  /// The tile that was touched, while it is being saved.
  Object? _touched;

  @override
  void didUpdateWidget(ChooseProjectScreen old) {
    super.didUpdateWidget(old);
    if (old.busy && !widget.busy) _touched = null;
  }

  void _tap(Object tile, VoidCallback send) {
    setState(() => _touched = tile);
    send();
  }

  static String _clock(DateTime at) {
    final local = at.toLocal();
    return '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
  }

  /// "Disan · on Cooling towers since 08:02".
  String _who(BuildContext context) {
    final result = widget.result;
    final current = result.current;
    final on = current == null
        ? null
        : current.kind == ActivityKind.transport
        ? context.t(TerminalTextKeys.transport)
        : current.project?.name;
    final what = on != null && current != null
        ? context.t(TerminalTextKeys.askOnProject, args: {'project': on, 'time': _clock(current.since)})
        : context.t(TerminalTextKeys.askNoProject, args: {'time': result.timeLocal});
    return switch (result.firstName) {
      final name? => context.t(TerminalTextKeys.askWho, args: {'name': name, 'what': what}),
      null => what,
    };
  }

  Widget _tile(
    BuildContext context, {
    required Object tile,
    required String title,
    required String detail,
    required VoidCallback send,
    bool quiet = false,
  }) {
    final saving = widget.busy && _touched == tile;
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 150),
      // While one is being saved, the others step back.
      opacity: widget.busy && !saving ? 0.4 : 1,
      child: Material(
        color: quiet ? Colors.transparent : JitanColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: saving
              ? const BorderSide(color: JitanColors.ink, width: 2.5)
              : const BorderSide(color: ChooseProjectScreen.hairline, width: 1.5),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: widget.busy ? null : () => _tap(tile, send),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TerminalStyles.choiceTitle),
                const SizedBox(height: 10),
                Text(
                  saving ? context.t(TerminalTextKeys.chooseSaving) : detail,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TerminalStyles.choiceDetail,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// The search, as the field it opens (Figma `1824:3`).
  Widget _search(BuildContext context) => SizedBox(
    width: 560,
    height: 76,
    child: Material(
      color: JitanColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: ChooseProjectScreen.hairline, width: 1.5),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: widget.busy ? null : widget.onOther,
        child: Padding(
          padding: const EdgeInsets.only(left: 26, right: 26),
          child: Row(
            children: [
              const Icon(Icons.search, size: 30, color: JitanColors.inkMuted),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  context.t(TerminalTextKeys.chooseAnotherHint),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TerminalStyles.choiceDetail,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final result = widget.result;
    final current = result.current;
    final keep = current?.project;
    final onTransport = current?.kind == ActivityKind.transport;
    final tiles = [
      // What they are on is not a choice: it is the line under the question,
      // and Keep.
      for (final project in result.projects.take(ChooseProjectScreen.recentShown))
        if (onTransport || project.id != keep?.id)
          _tile(
            context,
            tile: project.id,
            title: project.name,
            detail: ProjectText.detail(context, project),
            send: () => widget.onChoose(ProjectText.kindOf(project), project.id),
          ),
      if (!onTransport)
        _tile(
          context,
          tile: _transport,
          title: context.t(TerminalTextKeys.transport),
          detail: context.t(TerminalTextKeys.transportHint),
          send: () => widget.onChoose(ActivityKind.transport, null),
        ),
      if (widget.onStop case final stop? when keep != null && !onTransport)
        _tile(
          context,
          tile: _none,
          title: context.t(TerminalTextKeys.chooseNoProject),
          detail: context.t(TerminalTextKeys.stopProject),
          send: stop,
          quiet: true,
        ),
    ];
    final rows = (tiles.length / _across).ceil();
    return Stack(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(56, 28, 56, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(context.t(TerminalTextKeys.chooseTitle), style: TerminalStyles.question),
              const SizedBox(height: 6),
              Text(
                widget.failed ? context.t(TerminalTextKeys.chooseFailed) : _who(context),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TerminalStyles.choiceDetail.copyWith(color: widget.failed ? JitanColors.warning : JitanColors.inkMuted),
              ),
              const SizedBox(height: 28),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    // Two rows are tall; a third makes them all shorter, so
                    // nothing scrolls.
                    final width = ((constraints.maxWidth - (_across - 1) * _gap) / _across).floorToDouble();
                    final fits = rows == 0 ? _tallest : (constraints.maxHeight - (rows - 1) * _gap) / rows;
                    final height = fits < _tallest ? fits.floorToDouble() : _tallest;
                    return Align(
                      alignment: Alignment.topLeft,
                      child: Wrap(
                        spacing: _gap,
                        runSpacing: _gap,
                        children: [for (final tile in tiles) SizedBox(width: width, height: height, child: tile)],
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 24),
              AnimatedOpacity(
                duration: const Duration(milliseconds: 150),
                opacity: widget.busy ? 0.4 : 1,
                child: Row(
                  children: [
                    if (result.canChoose) _search(context),
                    const Spacer(),
                    SizedBox(
                      height: 76,
                      child: TerminalButton(
                        label: keep == null || onTransport
                            ? context.t(TerminalTextKeys.keepCurrent)
                            : context.t(TerminalTextKeys.keepProject, args: {'project': keep.name}),
                        onPressed: widget.busy ? null : widget.onKeep,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (widget.returnsIn case final time? when !widget.busy)
          // Starts again when a switch failed: the question waits once more.
          Positioned(left: 0, right: 0, bottom: 0, child: TimeLeft(key: ValueKey(widget.failed), time: time)),
      ],
    );
  }
}
