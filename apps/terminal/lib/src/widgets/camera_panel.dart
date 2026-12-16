import 'package:flutter/material.dart';
import 'package:jitan_ui/jitan_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../l10n/terminal_text_keys.dart';
import 'terminal_styles.dart';

/// A live camera that reports each QR value it reads. Values are credentials:
/// never shown or logged. Injected, so tests need no camera.
typedef QrCamera = Widget Function(ValueChanged<String> onRead);

Widget frontCamera(ValueChanged<String> onRead) => _FrontCamera(onRead: onRead);

class _FrontCamera extends StatefulWidget {
  const _FrontCamera({required this.onRead});

  final ValueChanged<String> onRead;

  @override
  State<_FrontCamera> createState() => _FrontCameraState();
}

class _FrontCameraState extends State<_FrontCamera> {
  // A tablet on a wall faces the person.
  final _scanner = MobileScannerController(formats: const [BarcodeFormat.qrCode], facing: CameraFacing.front);

  @override
  void dispose() {
    _scanner.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MobileScanner(
    controller: _scanner,
    onDetect: (capture) {
      final value = capture.barcodes.map((b) => b.rawValue).whereType<String>().where((v) => v.isNotEmpty).firstOrNull;
      if (value != null) widget.onRead(value);
    },
    errorBuilder: (context, error) => Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          context.t(TerminalTextKeys.cameraUnavailable),
          textAlign: TextAlign.center,
          style: TerminalStyles.small.copyWith(color: JitanColors.warmWhite),
        ),
      ),
    ),
  );
}

/// The camera window (Figma `1747:3`): dark, softly rounded, with one frame
/// that shows where to hold the phone.
class CameraPanel extends StatelessWidget {
  const CameraPanel({super.key, required this.camera, required this.onRead});

  final QrCamera camera;
  final ValueChanged<String> onRead;

  static const size = 600.0;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(maxWidth: size, maxHeight: size),
    child: AspectRatio(
      aspectRatio: 1,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(44),
        child: ColoredBox(
          color: JitanColors.ink,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Semantics(label: context.t(TerminalTextKeys.camera), child: camera(onRead)),
              IgnorePointer(
                child: FractionallySizedBox(
                  widthFactor: 0.5,
                  heightFactor: 0.5,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(36),
                      border: Border.all(color: JitanColors.surface.withValues(alpha: 0.9), width: 4),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
