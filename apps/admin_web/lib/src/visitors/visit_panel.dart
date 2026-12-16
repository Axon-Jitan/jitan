import 'package:flutter/material.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../l10n/admin_text_keys.dart';
import 'visit_text.dart';

/// Opens [visit] at the right; `true` when HR chose Check out. The page does
/// it and says so.
Future<bool> showVisitPanel(BuildContext context, {required Visit visit}) async =>
    await showJitanSidePanel<bool>(context, builder: (_) => _VisitPanel(visit: visit)) ?? false;

/// Figma `1758:252`: one visit on thin lines. Check out is offered only for
/// someone still inside, for a visitor who left without doing it themselves.
class _VisitPanel extends StatelessWidget {
  const _VisitPanel({required this.visit});

  final Visit visit;

  static const _line = Divider(height: 1, thickness: 1, color: JitanColors.inputBorder);

  @override
  Widget build(BuildContext context) => JitanSidePanel(
    leading: JitanInitials(JitanInitials.lettersOf(visit.name), size: 44),
    title: visit.name,
    subtitle: VisitText.status(context, visit),
    onClose: () => Navigator.of(context).pop(),
    body: JitanFactList(
      facts: [
        (context.t(AdminTextKeys.visitorsColumnVisiting), visit.host),
        (context.t(AdminTextKeys.visitorsPhone), visit.phone),
        if (visit.company case final company?) (context.t(AdminTextKeys.visitorsCompany), company),
        if (visit.plate case final plate?) (context.t(AdminTextKeys.visitorsPlate), plate),
        (context.t(AdminTextKeys.visitorsColumnArrived), VisitText.arrived(context, visit)),
        (context.t(AdminTextKeys.visitorsColumnLeft), visit.departureLocal ?? context.t(AdminTextKeys.visitorsNotYet)),
        (context.t(AdminTextKeys.visitorsTerminal), visit.terminalName),
      ],
    ),
    footer: visit.isHere ? _line : null,
    actions: [
      if (visit.isHere)
        JitanSecondaryButton(
          label: context.t(AdminTextKeys.visitorsCheckOut),
          onPressed: () => Navigator.of(context).pop(true),
        ),
    ],
  );
}
