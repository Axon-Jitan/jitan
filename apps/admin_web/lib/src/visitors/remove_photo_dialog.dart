import 'package:flutter/material.dart';
import 'package:jitan_api_client/jitan_api_client.dart';
import 'package:jitan_core/jitan_core.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../common/api_failure_text.dart';
import '../l10n/admin_text_keys.dart';

/// Asks HR to confirm removing [visit]'s photo and does it with [remove]
/// (Figma `1760:103`). The visit as the server answered once it is done,
/// `null` when HR cancelled.
Future<Visit?> showRemovePhotoDialog(
  BuildContext context, {
  required Visit visit,
  required Future<Visit> Function(Visit visit) remove,
}) => showJitanModal<Visit>(context, builder: (_) => RemovePhotoDialog(visit: visit, remove: remove));

/// A visitor asked for their photo to go before the week is out (product
/// owner, 2026-12-17). On the server it is cleared and audited under HR's
/// name; the visit stays.
class RemovePhotoDialog extends StatefulWidget {
  const RemovePhotoDialog({super.key, required this.visit, required this.remove});

  final Visit visit;
  final Future<Visit> Function(Visit visit) remove;

  @override
  State<RemovePhotoDialog> createState() => _RemovePhotoDialogState();
}

class _RemovePhotoDialogState extends State<RemovePhotoDialog> {
  bool _busy = false;
  ApiClientException? _failure;

  Future<void> _remove() async {
    setState(() {
      _busy = true;
      _failure = null;
    });
    try {
      final visit = await widget.remove(widget.visit);
      if (mounted) Navigator.of(context).pop(visit);
    } on ApiClientException catch (failure) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _failure = failure;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final failure = _failure;
    return JitanModal(
      width: 440,
      title: context.t(AdminTextKeys.visitorsRemovePhotoTitle, args: {'name': _firstName(widget.visit.name)}),
      subtitle: context.t(AdminTextKeys.visitorsRemovePhotoText),
      body: failure == null
          ? null
          : JitanInlineError(
              title: context.t(failureTextKeysFor(failure).title),
              message: context.t(failureTextKeysFor(failure).message),
            ),
      actions: [
        Wrap(
          alignment: WrapAlignment.end,
          spacing: 12,
          runSpacing: 10,
          children: [
            JitanSecondaryButton(
              label: context.t(CommonTextKeys.cancel),
              onPressed: _busy ? null : () => Navigator.of(context).pop(),
            ),
            JitanPrimaryButton(
              label: context.t(AdminTextKeys.visitorsRemovePhoto),
              color: JitanColors.errorStrong,
              busy: _busy,
              onPressed: _busy ? null : _remove,
            ),
          ],
        ),
      ],
    );
  }
}

String _firstName(String name) => name.trim().split(RegExp(r'\s+')).first;
