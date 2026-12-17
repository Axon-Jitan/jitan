import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:jitan_api_client/jitan_api_client.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../l10n/admin_text_keys.dart';
import 'visit_text.dart';

/// Opens [visit] at the right; `true` when HR chose Check out. The page does
/// it and says so.
Future<bool> showVisitPanel(BuildContext context, {required Visit visit, required VisitorsApi api}) async =>
    await showJitanSidePanel<bool>(context, builder: (_) => _VisitPanel(visit: visit, api: api)) ?? false;

/// Figma `1758:252`: who it is, their face, and the visit on thin lines.
/// Check out is offered only for someone still inside, for a visitor who left
/// without doing it themselves.
class _VisitPanel extends StatelessWidget {
  const _VisitPanel({required this.visit, required this.api});

  final Visit visit;
  final VisitorsApi api;

  static const _line = Divider(height: 1, thickness: 1, color: JitanColors.inputBorder);

  @override
  Widget build(BuildContext context) => JitanSidePanel(
    title: visit.name,
    subtitle: VisitText.status(context, visit),
    onClose: () => Navigator.of(context).pop(),
    body: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _VisitorFace(visit: visit, api: api),
        const SizedBox(height: 24),
        JitanFactList(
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

/// The visitor's face photo in the drawing's 96 px circle, while the server
/// keeps it (a week); their initials when there is none, while it loads, or
/// when it can't be loaded. The photo is held only while the panel is open.
class _VisitorFace extends StatefulWidget {
  const _VisitorFace({required this.visit, required this.api});

  final Visit visit;
  final VisitorsApi api;

  static const size = 96.0;

  @override
  State<_VisitorFace> createState() => _VisitorFaceState();
}

class _VisitorFaceState extends State<_VisitorFace> {
  Uint8List? _photo;

  @override
  void initState() {
    super.initState();
    if (widget.visit.hasPhoto) _load();
  }

  Future<void> _load() async {
    try {
      final photo = await widget.api.photo(widget.visit);
      if (mounted) setState(() => _photo = photo);
    } on ApiClientException {
      // The initials stay: the rest of the visit is still worth showing.
    }
  }

  @override
  Widget build(BuildContext context) {
    final photo = _photo;
    if (photo == null) {
      return JitanInitials(JitanInitials.lettersOf(widget.visit.name), size: _VisitorFace.size, round: true);
    }
    return ClipOval(
      child: Image.memory(
        photo,
        width: _VisitorFace.size,
        height: _VisitorFace.size,
        fit: BoxFit.cover,
        gaplessPlayback: true,
        semanticLabel: context.t(AdminTextKeys.visitorsPhoto, args: {'name': widget.visit.name}),
        errorBuilder: (context, _, _) =>
            JitanInitials(JitanInitials.lettersOf(widget.visit.name), size: _VisitorFace.size, round: true),
      ),
    );
  }
}
