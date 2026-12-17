import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../l10n/terminal_text_keys.dart';
import 'terminal_styles.dart';

/// Lets the photo step ask the live camera for one picture. The camera fills
/// in [take] while it is up; `null` means it can't take one.
class FaceShutter {
  Future<Uint8List?> Function()? _take;

  /// The camera that is up takes the photos from now on.
  void attach(Future<Uint8List?> Function() take) => _take = take;

  /// [take]'s camera is gone.
  void detach(Future<Uint8List?> Function() take) {
    if (_take == take) _take = null;
  }

  Future<Uint8List?> take() async => await _take?.call();
}

/// A live front camera for a visitor's face photo, which [FaceShutter.take]
/// takes. Injected, so tests need no camera.
typedef FaceCamera = Widget Function(FaceShutter shutter);

Widget frontFaceCamera(FaceShutter shutter) => _FrontFaceCamera(shutter: shutter);

class _FrontFaceCamera extends StatefulWidget {
  const _FrontFaceCamera({required this.shutter});

  final FaceShutter shutter;

  @override
  State<_FrontFaceCamera> createState() => _FrontFaceCameraState();
}

class _FrontFaceCameraState extends State<_FrontFaceCamera> {
  CameraController? _camera;
  bool _unavailable = false;

  @override
  void initState() {
    super.initState();
    widget.shutter.attach(_take);
    _open();
  }

  Future<void> _open() async {
    try {
      final cameras = await availableCameras();
      // A tablet on a wall faces the person.
      final front = cameras.where((c) => c.lensDirection == CameraLensDirection.front).firstOrNull ?? cameras.firstOrNull;
      if (front == null) throw CameraException('none', 'No camera.');
      // Medium is plenty for a face and keeps the JPEG well under
      // VisitRules.maxPhotoBytes.
      final camera = CameraController(
        front,
        ResolutionPreset.medium,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.jpeg,
      );
      await camera.initialize();
      if (!mounted) return camera.dispose();
      setState(() => _camera = camera);
    } on Object {
      if (mounted) setState(() => _unavailable = true);
    }
  }

  Future<Uint8List?> _take() async {
    final camera = _camera;
    if (camera == null || !camera.value.isInitialized || camera.value.isTakingPicture) return null;
    try {
      return await (await camera.takePicture()).readAsBytes();
    } on Object {
      return null;
    }
  }

  @override
  void dispose() {
    widget.shutter.detach(_take);
    _camera?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final camera = _camera;
    if (_unavailable) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            context.t(TerminalTextKeys.cameraUnavailable),
            textAlign: TextAlign.center,
            style: TerminalStyles.small.copyWith(color: JitanColors.warmWhite),
          ),
        ),
      );
    }
    if (camera == null) return const SizedBox.expand();
    // The preview fills the square window, cut like a photo, not squeezed.
    final size = camera.value.previewSize;
    return ClipRect(
      child: FittedBox(
        fit: BoxFit.cover,
        child: SizedBox(
          // The preview's size is the sensor's: landscape, so turned here.
          width: size?.height ?? 1,
          height: size?.width ?? 1,
          child: CameraPreview(camera),
        ),
      ),
    );
  }
}

/// The photo window (Figma `1757:63`): the camera window's shape, with an
/// oval that shows where the face goes.
class FacePanel extends StatelessWidget {
  const FacePanel({super.key, required this.camera, required this.shutter});

  final FaceCamera camera;
  final FaceShutter shutter;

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
              Semantics(label: context.t(TerminalTextKeys.camera), child: camera(shutter)),
              IgnorePointer(
                child: FractionallySizedBox(
                  widthFactor: 0.46,
                  heightFactor: 0.56,
                  child: DecoratedBox(
                    decoration: ShapeDecoration(
                      shape: OvalBorder(side: BorderSide(color: JitanColors.surface.withValues(alpha: 0.9), width: 4)),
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
