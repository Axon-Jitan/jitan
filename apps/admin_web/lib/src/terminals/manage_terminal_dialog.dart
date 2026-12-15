import 'package:flutter/material.dart';
import 'package:jitan_core/jitan_core.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../l10n/admin_text_keys.dart';
import 'terminal_text.dart';

/// What HR chose in a terminal's pop-up; the page does it and says so.
enum TerminalAction { edit, connect, deactivate, reactivate }

/// Opens [terminal]'s pop-up.
Future<TerminalAction?> showManageTerminalDialog(
  BuildContext context, {
  required Terminal terminal,
  required DateTime now,
}) => showJitanSidePanel<TerminalAction>(
  context,
  builder: (_) => _ManageTerminalDialog(terminal: terminal, now: now),
);

/// Figma a terminal (`1701:95`) and an inactive one (`1701:264`): the kind,
/// the serial number and the last scan on thin lines. What comes next is the
/// main button: Connect until a tablet is connected, Edit after. An inactive
/// terminal says so in a band, with Reactivate.
class _ManageTerminalDialog extends StatelessWidget {
  const _ManageTerminalDialog({required this.terminal, required this.now});

  final Terminal terminal;
  final DateTime now;

  bool get _isInactive => terminal.status == TerminalStatus.inactive;
  bool get _isConnected => terminal.status == TerminalStatus.online || terminal.status == TerminalStatus.offline;

  String _statusLine(BuildContext context) {
    final status = TerminalText.status(context, terminal.status);
    if (!_isConnected) return status;
    return context.t(
      AdminTextKeys.terminalStatusSeen,
      args: {'status': status, 'seen': TerminalText.lastSeen(context, terminal.lastSeen, now)},
    );
  }

  static const _line = Divider(height: 1, thickness: 1, color: JitanColors.inputBorder);

  Widget _row(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 14),
    child: Row(
      spacing: 16,
      children: [
        Text(label, style: JitanTextStyles.tableCell.copyWith(color: JitanColors.inkMuted)),
        // The value at the right end of its line (Figma `1701:95`).
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.end,
            overflow: TextOverflow.ellipsis,
            style: JitanTextStyles.tableCell,
          ),
        ),
      ],
    ),
  );

  Widget _details(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _line,
      _row(context.t(AdminTextKeys.terminalColumnType), terminal.type.name),
      _line,
      _row(context.t(AdminTextKeys.terminalSerial), terminal.serialNumber),
      _line,
      _row(context.t(AdminTextKeys.terminalLastScan), TerminalText.lastSeen(context, terminal.lastScan, now)),
      _line,
    ],
  );

  Widget _deactivate(BuildContext context) => TextButton(
    onPressed: () => Navigator.of(context).pop(TerminalAction.deactivate),
    style: TextButton.styleFrom(
      foregroundColor: JitanColors.errorStrong,
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
      minimumSize: Size.zero,
    ),
    child: Text(
      context.t(AdminTextKeys.terminalDeactivate),
      style: JitanTextStyles.tableCellStrong.copyWith(color: JitanColors.errorStrong),
    ),
  );

  List<Widget> _buttons(BuildContext context) {
    void edit() => Navigator.of(context).pop(TerminalAction.edit);
    void connect() => Navigator.of(context).pop(TerminalAction.connect);
    final editLabel = context.t(AdminTextKeys.terminalEdit);
    if (_isInactive) return [JitanPrimaryButton(label: editLabel, onPressed: edit)];
    if (_isConnected) {
      return [
        JitanSecondaryButton(label: context.t(AdminTextKeys.terminalReconnect), onPressed: connect),
        JitanPrimaryButton(label: editLabel, onPressed: edit),
      ];
    }
    return [
      JitanSecondaryButton(label: editLabel, onPressed: edit),
      JitanPrimaryButton(label: context.t(AdminTextKeys.terminalConnect), onPressed: connect),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final narrow = MediaQuery.sizeOf(context).width < JitanDimensions.phoneBreakpoint;
    return JitanSidePanel(
      title: terminal.name,
      subtitle: _statusLine(context),
      onClose: () => Navigator.of(context).pop(),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 20,
        children: [
          if (_isInactive)
            JitanInactiveBand(
              title: context.t(AdminTextKeys.terminalInactiveTitle),
              note: context.t(AdminTextKeys.terminalInactiveNote),
              actionLabel: context.t(AdminTextKeys.terminalReactivate),
              onAction: () => Navigator.of(context).pop(TerminalAction.reactivate),
            ),
          _details(context),
          // On a phone it gets a line of its own, under the details.
          if (narrow && !_isInactive) Align(alignment: Alignment.centerLeft, child: _deactivate(context)),
        ],
      ),
      footer: _line,
      leadingActions: narrow || _isInactive ? const [] : [_deactivate(context)],
      actions: [Wrap(alignment: WrapAlignment.end, spacing: 10, runSpacing: 10, children: _buttons(context))],
    );
  }
}

/// Figma "Deactivate?" (`1545:556`): one plain question; `true` to go ahead.
Future<bool> confirmTerminalDeactivate(BuildContext context, Terminal terminal) async =>
    await showJitanModal<bool>(
      context,
      builder: (dialog) => JitanModal(
        width: 440,
        title: dialog.t(AdminTextKeys.terminalDeactivateTitle, args: {'terminal': terminal.name}),
        subtitle: dialog.t(AdminTextKeys.terminalDeactivateText),
        actions: [
          Wrap(
            alignment: WrapAlignment.end,
            spacing: 12,
            runSpacing: 10,
            children: [
              JitanSecondaryButton(
                label: dialog.t(CommonTextKeys.cancel),
                onPressed: () => Navigator.of(dialog).pop(false),
              ),
              JitanPrimaryButton(
                label: dialog.t(AdminTextKeys.terminalDeactivate),
                color: JitanColors.errorStrong,
                onPressed: () => Navigator.of(dialog).pop(true),
              ),
            ],
          ),
        ],
      ),
    ) ??
    false;
