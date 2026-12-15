import 'package:flutter/material.dart';
import 'package:jitan_api_client/jitan_api_client.dart';
import 'package:jitan_core/jitan_core.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../groups/group_state_text.dart';
import '../l10n/admin_text_keys.dart';
import 'connect_terminal_dialog.dart';
import 'manage_terminal_dialog.dart';
import 'terminal_dialog.dart';
import 'terminals_controller.dart';
import 'terminals_table.dart';

/// HR/Admin "Terminals" (Figma `1701:2`; no results `1545:830`, nothing
/// yet `1545:955`): the shared tablets, used by employees of every company.
class TerminalsScreen extends StatefulWidget {
  const TerminalsScreen({super.key, required this.api, this.clock});

  final TerminalsApi api;
  final DateTime Function()? clock;

  @override
  State<TerminalsScreen> createState() => _TerminalsScreenState();
}

class _TerminalsScreenState extends State<TerminalsScreen> {
  late final _controller = TerminalsController(widget.api)..load();

  DateTime get _now => (widget.clock ?? DateTime.now)();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _say(String text, {bool failed = false}) => showJitanToast(context, text, failed: failed);

  Future<Terminal?> _edit([Terminal? terminal]) => showTerminalDialog(context, api: widget.api, terminal: terminal);

  Future<void> _connect(Terminal terminal) async {
    await showConnectTerminalDialog(context, api: widget.api, terminal: terminal);
    await _controller.load();
  }

  /// "Continue": the tablet is connected right after the terminal is saved.
  Future<void> _add() async {
    final created = await _edit();
    if (created == null || !mounted) return;
    await _controller.load();
    if (mounted) await _connect(created);
  }

  Future<void> _open(Terminal terminal) async {
    final action = await showManageTerminalDialog(context, terminal: terminal, now: _now);
    if (action == null || !mounted) return;
    switch (action) {
      case TerminalAction.edit:
        final saved = await _edit(terminal);
        if (saved != null && mounted) _say(context.t(AdminTextKeys.terminalSaved, args: {'terminal': saved.name}));
        await _controller.load();
      case TerminalAction.connect:
        await _connect(terminal);
      case TerminalAction.deactivate:
        final sure = await confirmTerminalDeactivate(context, terminal);
        if (sure) await _change(() => widget.api.deactivate(terminal), AdminTextKeys.terminalDeactivated);
      case TerminalAction.reactivate:
        await _change(() => widget.api.reactivate(terminal), AdminTextKeys.terminalReactivated);
    }
  }

  /// Runs [change]; the toast follows the server's answer, never before it.
  Future<void> _change(Future<Terminal> Function() change, String doneKey) async {
    try {
      final done = await change();
      if (mounted) _say(context.t(doneKey, args: {'terminal': done.name}));
    } on ApiClientException {
      if (mounted) _say(context.t(AdminTextKeys.terminalChangeFailed), failed: true);
    }
    await _controller.load();
  }

  bool get _hasRecords => switch (_controller.state) {
    TerminalsLoaded(:final terminals) => terminals.isNotEmpty,
    _ => false,
  };

  @override
  Widget build(BuildContext context) => JitanListPage(
    top: ListenableBuilder(
      listenable: _controller,
      builder: (context, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // With terminals to show, the toolbar says it all: the counts are on the tabs, Add is beside them.
          JitanPageHeader(
            title: context.t(AdminTextKeys.terminalsTitle),
            subtitle: _hasRecords ? null : context.t(AdminTextKeys.terminalsSubtitle),
          ),
          if (_hasRecords) ...[const SizedBox(height: 24), _toolbar(context), const SizedBox(height: 16)],
        ],
      ),
    ),
    list: [ListenableBuilder(listenable: _controller, builder: (context, _) => _content(context))],
  );

  /// One line, all one height (Figma `1701:2`), as on Companies and
  /// Locations: at the left what is shown, plain tabs with their counts; at
  /// the right search and Add. Narrower, the tabs go above the other two.
  Widget _toolbar(BuildContext context) {
    final state = _controller.state;
    final terminals = state is TerminalsLoaded ? state.terminals : const <Terminal>[];
    final inactive = terminals.where((terminal) => terminal.status == TerminalStatus.inactive).length;
    final search = JitanSearchField(
      clearTooltip: context.t(CommonTextKeys.searchClear),
      outlined: true,
      leadingIcon: true,
      height: JitanDimensions.controlHeight,
      hintText: context.t(AdminTextKeys.terminalsSearch),
      onChanged: _controller.updateSearch,
    );
    final tabs = JitanTextTabs<TerminalStatusFilter?>(
      options: [
        (null, context.t(AdminTextKeys.terminalsFilterAll)),
        (TerminalStatusFilter.active, context.t(CommonTextKeys.statusActive)),
        (TerminalStatusFilter.inactive, context.t(CommonTextKeys.statusInactive)),
      ],
      counts: {
        null: terminals.length,
        TerminalStatusFilter.active: terminals.length - inactive,
        TerminalStatusFilter.inactive: inactive,
      },
      height: JitanDimensions.controlHeight,
      value: _controller.status,
      onChanged: _controller.updateStatus,
    );
    final add = JitanPrimaryButton(
      label: context.t(AdminTextKeys.terminalAdd),
      icon: Icons.add,
      height: JitanDimensions.controlHeight,
      onPressed: _add,
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < JitanDimensions.phoneBreakpoint) {
          return Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 12, children: [tabs, search, add]);
        }
        if (constraints.maxWidth < _oneLineFrom) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 12,
            children: [
              tabs,
              Row(
                spacing: 12,
                children: [
                  Expanded(child: search),
                  add,
                ],
              ),
            ],
          );
        }
        return Row(
          spacing: 12,
          children: [
            Expanded(
              child: Align(alignment: Alignment.centerLeft, child: tabs),
            ),
            SizedBox(width: 260, child: search),
            add,
          ],
        );
      },
    );
  }

  /// From this width the tabs, the search and Add fit on one line.
  static const _oneLineFrom = 860.0;

  Widget _content(BuildContext context) => switch (_controller.state) {
    TerminalsLoading() => _centered(JitanLoadingState(label: context.t(AdminTextKeys.terminalsLoading))),
    TerminalsFailed() => SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.only(top: 20),
        child: GroupStateText(context.t(AdminTextKeys.terminalsLoadFailed), onRetry: _controller.load),
      ),
    ),
    TerminalsLoaded(terminals: []) => SliverToBoxAdapter(
      child: JitanEmptyPage(
        title: context.t(AdminTextKeys.terminalsEmptyTitle),
        message: context.t(AdminTextKeys.terminalsEmptyText),
        actionLabel: context.t(AdminTextKeys.terminalAdd),
        onAction: _add,
      ),
    ),
    TerminalsLoaded() => switch (_controller.visible) {
      [] => SliverToBoxAdapter(child: _nothingShown(context)),
      final terminals => TerminalsTable(terminals: terminals, now: _now, onOpen: _open),
    },
  };

  /// Nothing to show, said for what HR did: a search or a status (`1545:830`).
  Widget _nothingShown(BuildContext context) {
    final (title, message) = switch ((_controller.search, _controller.status)) {
      ('', TerminalStatusFilter.inactive) => (
        AdminTextKeys.terminalsNoInactiveTitle,
        AdminTextKeys.terminalsNoInactiveText,
      ),
      ('', TerminalStatusFilter.active) => (AdminTextKeys.terminalsNoActiveTitle, AdminTextKeys.terminalsNoActiveText),
      _ => (AdminTextKeys.terminalsNoMatchTitle, AdminTextKeys.terminalsNoMatchText),
    };
    return JitanNoResults(title: context.t(title), message: context.t(message));
  }

  static Widget _centered(Widget child) => JitanTableStateSliver(child: child);
}
