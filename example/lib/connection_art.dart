import 'package:flutter/widgets.dart';

/// A phone and a loose USB cable for the empty device list.
class ConnectionArt extends CustomPainter {
  const ConnectionArt();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 240, size.height / 152);
    const ink = Color(0xff154641);
    const mint = Color(0xff77dfbd);
    final fill = Paint();
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 4
      ..color = ink;
    void box(double x, double y, double w, double h, double r, Color color) {
      final rect = RRect.fromRectAndRadius(
        Rect.fromLTWH(x, y, w, h),
        Radius.circular(r),
      );
      canvas.drawRRect(rect, fill..color = color);
      canvas.drawRRect(rect, stroke);
    }

    canvas.drawCircle(
      const Offset(118, 76),
      74,
      fill..color = const Color(0xffe1f6ee),
    );
    for (final point in const [
      Offset(38, 74),
      Offset(141, 21),
      Offset(211, 99),
    ]) {
      canvas.drawCircle(point, 3, fill..color = mint);
    }
    canvas.drawPath(
      Path()
        ..moveTo(97, 114)
        ..cubicTo(97, 161, 192, 154, 181, 111)
        ..cubicTo(171, 74, 132, 113, 164, 119)
        ..quadraticBezierTo(186, 121, 193, 80),
      stroke,
    );
    canvas.save();
    canvas.translate(97, 68);
    canvas.rotate(-.13);
    box(-32, -54, 64, 110, 11, ink);
    box(-32, -54, 60, 106, 10, const Color(0xffffffff));
    box(-26, -46, 48, 83, 5, mint);
    canvas.drawLine(const Offset(-7, 44), const Offset(3, 44), stroke);
    canvas.drawCircle(
      const Offset(-2, -5),
      17,
      fill..color = const Color(0xffffffff),
    );
    canvas.drawPath(
      Path()
        ..moveTo(-2, 5)
        ..lineTo(-2, -15)
        ..moveTo(-9, -8)
        ..lineTo(-2, -15)
        ..lineTo(5, -8),
      stroke,
    );
    canvas.restore();
    canvas.save();
    canvas.translate(193, 73);
    canvas.rotate(.32);
    box(-9, -34, 18, 19, 2, const Color(0xffffffff));
    box(-14, -18, 28, 29, 5, mint);
    canvas.drawLine(const Offset(-4, -26), const Offset(4, -26), stroke);
    canvas.restore();
    for (final x in [-1, 0, 1]) {
      canvas.drawLine(
        Offset(174 + x * 10, 29 - x * 4),
        Offset(171 + x * 16, 20 - x * 6),
        stroke..color = const Color(0xff0b967c),
      );
    }
  }

  @override
  bool shouldRepaint(ConnectionArt oldDelegate) => false;
}
