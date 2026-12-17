import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:jitan_api_client/jitan_api_client.dart';
import 'package:jitan_core/jitan_core.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../../common/api_failure_text.dart';
import '../../l10n/admin_text_keys.dart';
import 'temporary_qr_controller.dart';
import '../../auth/browser_setup_link.dart';

/// The QR of a temporary QR (Figma `1691:167`, also the last step of Add
/// employee): the code alone, "Works once · Expires in 09:57", and one way
/// out for someone who can't scan it, the setup link. What to do with the
/// code is said above it, by [instruction]. Expired, the code is no longer
/// drawn. The value is never shown as text.
class TemporaryQrPanel extends StatelessWidget {
  const TemporaryQrPanel({
    super.key,
    required this.controller,
    required this.fullName,
    required this.callName,
    this.size = 232,
  });

  final TemporaryQrController controller;

  /// For screen readers.
  final String fullName;

  /// The name the instruction uses ("Ask Lars to scan it…").
  final String callName;
  final double size;

  bool get _recovery => controller.purpose == TemporaryQrPurpose.recovery;

  static String _clockText(Duration d) =>
      '${d.inMinutes.toString().padLeft(2, '0')}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

  /// The panel's one height in every state (loading, the code, expired,
  /// failed), so the pop-up never jumps (product owner, 2026-11-11). Only a
  /// long translation on a narrow phone makes it taller rather than cut.
  double get height => size + 78;

  /// What to do with the code, for the line under the pop-up's title.
  static String instruction(BuildContext context, TemporaryQrPurpose purpose, String callName) => context.t(
    purpose == TemporaryQrPurpose.recovery
        ? AdminTextKeys.temporaryQrRecoveryInstruction
        : AdminTextKeys.temporaryQrOnboardingInstruction,
    args: {'name': callName},
  );

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: BoxConstraints(minHeight: height),
    child: _content(context),
  );

  Widget _content(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final expired = controller.isExpired;
      return switch ((controller.qr, controller.failure)) {
        (_, final failure?) => _error(context, failure),
        (final qr?, _) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // The code alone: no card around it.
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Center(
                child: expired
                    ? SizedBox.square(dimension: size)
                    : JitanQrCode(
                        data: qr.qrCode,
                        size: size,
                        framed: false,
                        semanticLabel: context.t(AdminTextKeys.temporaryQrSemantics, args: {'name': fullName}),
                      ),
              ),
            ),
            const SizedBox(height: 14),
            if (expired) ...[
              Text(
                context.t(AdminTextKeys.temporaryQrExpired),
                textAlign: TextAlign.center,
                style: JitanTextStyles.tableCellStrong.copyWith(fontSize: 15),
              ),
              const SizedBox(height: 6),
            ],
            Text(
              expired
                  ? context.t(AdminTextKeys.temporaryQrExpiredText)
                  : context.t(AdminTextKeys.temporaryQrFacts, args: {'time': _clockText(controller.remaining)}),
              textAlign: TextAlign.center,
              style: _quiet,
            ),
            if (!expired)
              Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(context.t(AdminTextKeys.setupCantScan), style: _quiet),
                  _CopySetupLink(link: () => browserSetupLink(Uri.base, qr.qrCode, recovery: _recovery).toString()),
                ],
              ),
          ],
        ),
        _ => SizedBox(
          height: height,
          child: JitanLoadingState(label: context.t(AdminTextKeys.temporaryQrLoading)),
        ),
      };
    },
  );

  static final _quiet = JitanTextStyles.tableCell.copyWith(fontSize: 13, color: JitanColors.inkMuted);

  /// Done on the right. A new QR is only offered once the code has expired
  /// (Close and a primary Make a new QR): closing and opening again already
  /// replaces a good one.
  static List<Widget> actions(BuildContext context, TemporaryQrController controller, {required VoidCallback onDone}) =>
      [
        if (controller.isExpired)
          Wrap(
            alignment: WrapAlignment.end,
            spacing: 12,
            runSpacing: 10,
            children: [
              JitanSecondaryButton(label: context.t(AdminTextKeys.temporaryQrClose), onPressed: onDone),
              JitanPrimaryButton(
                label: context.t(AdminTextKeys.temporaryQrMakeNew),
                busy: controller.generating,
                onPressed: controller.generating ? null : controller.generate,
              ),
            ],
          )
        else
          JitanSecondaryButton(label: context.t(AdminTextKeys.temporaryQrDone), onPressed: onDone),
      ];

  Widget _error(BuildContext context, ApiClientException failure) {
    final keys = failureTextKeysFor(failure);
    return SizedBox(
      height: height,
      child: JitanErrorState(
        title: context.t(keys.title),
        message: context.t(keys.message),
        retryLabel: context.t(CommonTextKeys.retry),
        onRetry: controller.generate,
      ),
    );
  }
}

/// "Copy setup link"; once copied, "✓ Link copied" in its place for two
/// seconds (Figma `1769:2`): said where HR clicked, since a message at the
/// bottom of the page would be behind the pop-up.
class _CopySetupLink extends StatefulWidget {
  const _CopySetupLink({required this.link});

  final String Function() link;

  @override
  State<_CopySetupLink> createState() => _CopySetupLinkState();
}

class _CopySetupLinkState extends State<_CopySetupLink> {
  static const _shown = Duration(seconds: 2);

  bool _copied = false;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _copy() async {
    try {
      await Clipboard.setData(ClipboardData(text: widget.link()));
    } catch (_) {
      if (mounted) showJitanToast(context, context.t(AdminTextKeys.setupCopyFailed), failed: true);
      return;
    }
    if (!mounted) return;
    setState(() => _copied = true);
    _timer?.cancel();
    _timer = Timer(_shown, () {
      if (mounted) setState(() => _copied = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final style = TemporaryQrPanel._quiet.copyWith(fontWeight: FontWeight.w500, color: JitanColors.ink);
    return TextButton(
      style: TextButton.styleFrom(
        foregroundColor: JitanColors.ink,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        minimumSize: const Size(0, 32),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      onPressed: _copied ? null : _copy,
      child: Semantics(
        liveRegion: _copied,
        child: _copied
            ? Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 4,
                children: [
                  const Icon(Icons.check, size: 14, color: JitanColors.ink),
                  Text(context.t(AdminTextKeys.setupCopied), style: style),
                ],
              )
            : Text(context.t(AdminTextKeys.setupCopy), style: style),
      ),
    );
  }
}
