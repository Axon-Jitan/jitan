import 'package:flutter/material.dart';
import 'package:jitan_ui/jitan_ui.dart';

/// The small tile with a location pin (Figma `Location mark`, 2026-12-11):
/// the pin in the brand's vermilion for an active location, muted when
/// deactivated.
class LocationMark extends StatelessWidget {
  const LocationMark({super.key, required this.active, this.size = 44});

  final bool active;

  /// 44 before a title; 32 in a list's row, as the initials of a company.
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(color: JitanColors.warmWhite, borderRadius: BorderRadius.circular(size * 12 / 44)),
    child: CustomPaint(
      size: Size.square(size * 24 / 44),
      painter: _PinPainter(active ? JitanColors.vermilion : JitanColors.inkMuted),
    ),
  );
}

/// The outlined location pin (Material Symbols "location_on", 24×24 grid),
/// drawn from its path so it matches Figma exactly.
class _PinPainter extends CustomPainter {
  const _PinPainter(this.color);

  final Color color;

  static final _pin = Path()
    // The dot.
    ..moveTo(13.41, 11.41)
    ..quadraticBezierTo(14, 10.83, 14, 10)
    ..quadraticBezierTo(14, 9.17, 13.41, 8.59)
    ..quadraticBezierTo(12.82, 8.01, 12, 8)
    ..quadraticBezierTo(11.18, 7.99, 10.59, 8.59)
    ..quadraticBezierTo(10, 9.19, 10, 10)
    ..quadraticBezierTo(10, 10.81, 10.59, 11.41)
    ..quadraticBezierTo(11.18, 12.01, 12, 12)
    ..quadraticBezierTo(12.82, 11.99, 13.41, 11.41)
    ..close()
    // The inside of the pin (left open).
    ..moveTo(12, 19.35)
    ..quadraticBezierTo(15.05, 16.55, 16.53, 14.26)
    ..quadraticBezierTo(18, 11.98, 18, 10.2)
    ..quadraticBezierTo(18, 7.47, 16.26, 5.74)
    ..quadraticBezierTo(14.53, 4, 12, 4)
    ..quadraticBezierTo(9.47, 4, 7.74, 5.74)
    ..quadraticBezierTo(6, 7.47, 6, 10.2)
    ..quadraticBezierTo(6, 11.98, 7.48, 14.26)
    ..quadraticBezierTo(8.96, 16.54, 12, 19.35)
    ..close()
    // The outline.
    ..moveTo(12, 22)
    ..quadraticBezierTo(7.98, 18.57, 5.99, 15.64)
    ..quadraticBezierTo(4, 12.71, 4, 10.2)
    ..quadraticBezierTo(4, 6.45, 6.41, 4.22)
    ..quadraticBezierTo(8.82, 1.99, 12, 2)
    ..quadraticBezierTo(15.18, 2.01, 17.59, 4.22)
    ..quadraticBezierTo(20, 6.43, 20, 10.2)
    ..quadraticBezierTo(20, 12.7, 18.01, 15.64)
    ..quadraticBezierTo(16.03, 18.58, 12, 22)
    ..close()
    ..fillType = PathFillType.evenOdd;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..scale(size.width / 24, size.height / 24)
      ..drawPath(_pin, Paint()..color = color)
      ..restore();
  }

  @override
  bool shouldRepaint(_PinPainter oldDelegate) => oldDelegate.color != color;
}
