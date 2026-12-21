import 'package:flutter/material.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../onboarding/qr_scanner_view.dart';
import 'mobile_widgets.dart';

/// The camera window of "Scan your setup QR" and "Forgot your password?"
/// (Figma `1893:20`, 2026-12-21): one dark window, radius 24, that fills the
/// room the page gives it, the live camera filling it. Soft rounded warm white
/// corners mark a 240 square in the middle, the hint 20 under it. A soft ink
/// shade lies over the camera everywhere but the square, and the hint stands
/// in warm white on a small ink pill, so both read in a bright room (Figma
/// `1898:29`; brand colours only). While a scanned QR is being verified
/// ([busy]) the camera stops and a progress indicator stands in the square
/// instead of the hint.
class QrCameraFrame extends StatelessWidget {
  const QrCameraFrame({
    super.key,
    required this.scannerView,
    required this.onDetected,
    required this.busy,
    required this.hint,
  });

  final QrScannerView scannerView;
  final ValueChanged<String> onDetected;
  final bool busy;
  final String hint;

  /// The corners and the hint fit with room around them on a small phone.
  static const minHeight = 300.0;
  static const square = 240.0;

  /// The hint's pill: one line, so the square's place is known to the shade.
  static const hintHeight = 30.0;
  static const hintGap = 20.0;

  /// How dark the shade around the square is.
  static const shadeOpacity = 0.45;

  @override
  Widget build(BuildContext context) => RoomFill(
    minHeight: minHeight,
    child: ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: Stack(
        fit: StackFit.expand,
        children: [
          const ColoredBox(color: JitanColors.ink),
          if (!busy) scannerView(onDetected),
          const IgnorePointer(child: CustomPaint(painter: _ShadePainter())),
          IgnorePointer(
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox.square(
                    dimension: square,
                    child: CustomPaint(
                      painter: const _CornersPainter(),
                      child: busy ? const Center(child: CircularProgressIndicator(color: JitanColors.warmWhite)) : null,
                    ),
                  ),
                  const SizedBox(height: hintGap),
                  // Kept while busy (hidden), so nothing moves.
                  SizedBox(
                    height: hintHeight,
                    child: Opacity(
                      opacity: busy ? 0 : 1,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: JitanColors.ink.withValues(alpha: 0.85),
                          borderRadius: BorderRadius.circular(hintHeight / 2),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          child: Center(
                            widthFactor: 1,
                            child: Text(
                              hint,
                              textAlign: TextAlign.center,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: JitanMobileTextStyles.noteTitle.copyWith(
                                fontSize: 13,
                                height: 16 / 13,
                                fontWeight: FontWeight.w500,
                                color: JitanColors.warmWhite,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// The soft ink shade over the camera, with the square left clear: the
/// square stands where the centred column of square, gap and hint puts it.
class _ShadePainter extends CustomPainter {
  const _ShadePainter();

  @override
  void paint(Canvas canvas, Size size) {
    const column = QrCameraFrame.square + QrCameraFrame.hintGap + QrCameraFrame.hintHeight;
    final square = Rect.fromLTWH(
      (size.width - QrCameraFrame.square) / 2,
      (size.height - column) / 2,
      QrCameraFrame.square,
      QrCameraFrame.square,
    );
    final shade = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size)
      ..addRRect(RRect.fromRectAndRadius(square, const Radius.circular(_CornersPainter._radius)));
    canvas.drawPath(shade, Paint()..color = JitanColors.ink.withValues(alpha: QrCameraFrame.shadeOpacity));
  }

  @override
  bool shouldRepaint(_ShadePainter oldDelegate) => false;
}

/// Four warm white corners, 40 long, 4 thick, rounded (radius 14) with soft ends.
class _CornersPainter extends CustomPainter {
  const _CornersPainter();

  static const _length = 38.0;
  static const _radius = 14.0;
  static const _inset = 2.0;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = JitanColors.warmWhite
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    // The top-left corner; the others are it turned about the middle.
    final corner = Path()
      ..moveTo(_inset, _length)
      ..lineTo(_inset, _inset + _radius)
      ..arcToPoint(const Offset(_inset + _radius, _inset), radius: const Radius.circular(_radius))
      ..lineTo(_length, _inset);
    final centre = size.center(Offset.zero);
    for (var turn = 0; turn < 4; turn++) {
      canvas
        ..save()
        ..translate(centre.dx, centre.dy)
        ..rotate(turn * 1.5707963267948966)
        ..translate(-centre.dx, -centre.dy)
        ..drawPath(corner, paint)
        ..restore();
    }
  }

  @override
  bool shouldRepaint(_CornersPainter oldDelegate) => false;
}
