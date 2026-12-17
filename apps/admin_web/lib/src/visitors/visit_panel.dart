import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:jitan_api_client/jitan_api_client.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../l10n/admin_text_keys.dart';
import 'remove_photo_dialog.dart';
import 'visit_text.dart';

/// Opens [visit] at the right; `true` when HR chose Check out. The page does
/// it and says so. [removePhoto] removes the visitor's photo at their request
/// (Figma `1760:2`); it is done from here, so the panel stays open.
Future<bool> showVisitPanel(
  BuildContext context, {
  required Visit visit,
  required VisitorsApi api,
  required Future<Visit> Function(Visit visit) removePhoto,
}) async =>
    await showJitanSidePanel<bool>(
      context,
      builder: (_) => _VisitPanel(visit: visit, api: api, removePhoto: removePhoto),
    ) ??
    false;

/// Figma `1758:252`: who it is, their face, and the visit on thin lines.
/// Check out is offered only for someone still inside, for a visitor who left
/// without doing it themselves.
class _VisitPanel extends StatelessWidget {
  const _VisitPanel({required this.visit, required this.api, required this.removePhoto});

  final Visit visit;
  final VisitorsApi api;
  final Future<Visit> Function(Visit visit) removePhoto;

  static const _line = Divider(height: 1, thickness: 1, color: JitanColors.inputBorder);

  @override
  Widget build(BuildContext context) => JitanSidePanel(
    title: visit.name,
    subtitle: VisitText.status(context, visit),
    onClose: () => Navigator.of(context).pop(),
    body: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _VisitorFace(visit: visit, api: api, removePhoto: removePhoto),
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
/// Beside a photo, Remove photo; once the server removed it, the initials.
class _VisitorFace extends StatefulWidget {
  const _VisitorFace({required this.visit, required this.api, required this.removePhoto});

  final Visit visit;
  final VisitorsApi api;
  final Future<Visit> Function(Visit visit) removePhoto;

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

  Future<void> _remove() async {
    final removed = await showRemovePhotoDialog(context, visit: widget.visit, remove: widget.removePhoto);
    if (removed == null || !mounted) return;
    setState(() => _photo = null);
    showJitanToast(context, context.t(AdminTextKeys.visitorsPhotoRemoved, args: {'name': removed.name}));
  }

  @override
  Widget build(BuildContext context) {
    final photo = _photo;
    if (photo == null) {
      return JitanInitials(JitanInitials.lettersOf(widget.visit.name), size: _VisitorFace.size, round: true);
    }
    return Wrap(
      spacing: 24,
      runSpacing: 16,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        _face(context, photo),
        JitanSecondaryButton(label: context.t(AdminTextKeys.visitorsRemovePhoto), onPressed: _remove),
      ],
    );
  }

  Widget _face(BuildContext context, Uint8List photo) => ClipOval(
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
