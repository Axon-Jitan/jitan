import 'package:flutter/widgets.dart';

/// The four tabs of the Employee App.
enum EmployeeNavIcon { home, period, qr, profile }

/// A tab's icon as Figma draws it (`1611:194`): 28 × 24, one line weight,
/// rounded corners.
class EmployeeNavIconView extends StatelessWidget {
  const EmployeeNavIconView({super.key, required this.icon, required this.color});

  final EmployeeNavIcon icon;
  final Color color;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(child: CustomPaint(size: const Size(28, 24), painter: _NavIconPainter(icon, color)));
}

class _NavIconPainter extends CustomPainter {
  const _NavIconPainter(this.icon, this.color);

  final EmployeeNavIcon icon;
  final Color color;

  static const _line = 1.8;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = _line
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final fill = Paint()..color = color;
    // A shape Figma outlines on its inside edge.
    RRect inside(double x, double y, double w, double h, double radius, [double line = _line]) => RRect.fromRectAndRadius(
      Rect.fromLTWH(x, y, w, h).deflate(line / 2),
      Radius.circular((radius - line / 2).clamp(0, double.infinity)),
    );
    RRect solid(double x, double y, double w, double h) => RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), const Radius.circular(1));
    switch (icon) {
      case EmployeeNavIcon.home:
        canvas.drawPath(
          Path()
            ..moveTo(5, 10)
            ..lineTo(14, 3)
            ..lineTo(23, 10)
            ..lineTo(23, 21)
            ..lineTo(5, 21)
            ..close(),
          stroke,
        );
        canvas.drawRRect(inside(12, 15, 5, 6, 1, 1.6), stroke..strokeWidth = 1.6);
      case EmployeeNavIcon.period:
        canvas.drawCircle(const Offset(14, 12), 10 - _line / 2, stroke);
        canvas.drawRRect(solid(13, 5, 2, 8), fill);
        canvas.drawRRect(solid(13, 11, 6, 2), fill);
      case EmployeeNavIcon.qr:
        for (final (x, y) in const [(5.0, 3.0), (17.0, 3.0), (5.0, 15.0)]) {
          canvas.drawRRect(inside(x, y, 6, 6, 1), stroke);
        }
        for (final (x, y) in const [(17.0, 15.0), (21.0, 15.0), (17.0, 19.0), (21.0, 19.0)]) {
          canvas.drawRRect(solid(x, y, 3, 3), fill);
        }
      case EmployeeNavIcon.profile:
        canvas.drawCircle(const Offset(14, 6), 4 - _line / 2, stroke);
        canvas.drawRRect(inside(5, 13, 18, 9, 4.5), stroke);
    }
  }

  @override
  bool shouldRepaint(_NavIconPainter old) => old.icon != icon || old.color != color;
}
