import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

class LandmarkSketchBackground extends StatelessWidget {
  const LandmarkSketchBackground({super.key});

  @override
  Widget build(BuildContext context) {
    return const IgnorePointer(
      child: ExcludeSemantics(
        child: CustomPaint(
          painter: _LandmarkBackdropPainter(),
          child: SizedBox.expand(),
        ),
      ),
    );
  }
}

class _LandmarkBackdropPainter extends CustomPainter {
  const _LandmarkBackdropPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.saveLayer(
      Offset.zero & size,
      Paint()..color = const Color(0x20FFFFFF),
    );
    final unit = math.min(size.width, size.height) / 390;
    _drawAt(
      canvas,
      _drawGates,
      Offset(-35 * unit, size.height * 0.62),
      unit * 1.35,
    );
    _drawAt(
      canvas,
      _drawChurch,
      Offset(size.width - 110 * unit, 70 * unit),
      unit * 1.05,
    );
    _drawAt(
      canvas,
      _drawPond,
      Offset(size.width - 130 * unit, size.height * 0.7),
      unit * 1.35,
    );
    canvas.restore();
  }

  void _drawAt(
    Canvas canvas,
    void Function(Canvas) draw,
    Offset offset,
    double scale,
  ) {
    canvas.save();
    canvas.translate(offset.dx, offset.dy);
    canvas.scale(scale);
    draw(canvas);
    canvas.restore();
  }

  void _drawGates(Canvas canvas) {
    final stone = Paint()..color = const Color(0xFFD8BC8D);
    final outline = _stroke(const Color(0xFF927341), 2.2);
    final lightLine = _stroke(const Color(0xFFB88C4B), 1.1);
    final outer = Path()
      ..moveTo(13, 91)
      ..lineTo(13, 43)
      ..quadraticBezierTo(13, 18, 60, 12)
      ..quadraticBezierTo(107, 18, 107, 43)
      ..lineTo(107, 91)
      ..close();
    canvas.drawPath(outer, stone);
    canvas.drawPath(outer, outline);

    final arch = Path()
      ..moveTo(37, 91)
      ..lineTo(37, 56)
      ..cubicTo(37, 31, 83, 31, 83, 56)
      ..lineTo(83, 91)
      ..close();
    canvas.drawPath(arch, Paint()..color = const Color(0xFFF7F0E4));
    canvas.drawPath(arch, lightLine);
    canvas.drawLine(const Offset(20, 45), const Offset(100, 45), lightLine);
    canvas.drawLine(const Offset(20, 51), const Offset(36, 51), lightLine);
    canvas.drawLine(const Offset(84, 51), const Offset(100, 51), lightLine);
    canvas.drawLine(const Offset(60, 13), const Offset(60, 4), outline);
    canvas.drawCircle(
      const Offset(60, 4),
      2.2,
      Paint()..color = AppColors.green,
    );
    canvas.drawLine(const Offset(6, 92), const Offset(114, 92), outline);
    canvas.drawLine(const Offset(22, 97), const Offset(99, 97), lightLine);
  }

  void _drawChurch(Canvas canvas) {
    final stone = Paint()..color = const Color(0xFFE4CFAB);
    final ochre = Paint()..color = const Color(0xFFC3914D);
    final outline = _stroke(const Color(0xFF927341), 2);
    final fineLine = _stroke(const Color(0xFFB88C4B), 1.1);

    final base = Path()
      ..moveTo(19, 91)
      ..lineTo(19, 57)
      ..lineTo(60, 39)
      ..lineTo(101, 57)
      ..lineTo(101, 91)
      ..close();
    canvas.drawPath(base, stone);
    canvas.drawPath(base, outline);
    canvas.drawRect(const Rect.fromLTRB(27, 60, 93, 91), stone);
    canvas.drawRect(const Rect.fromLTRB(27, 60, 93, 91), fineLine);

    final dome = Path()
      ..moveTo(42, 44)
      ..cubicTo(43, 13, 77, 13, 78, 44)
      ..close();
    canvas.drawPath(dome, ochre);
    canvas.drawPath(dome, outline);
    canvas.drawLine(const Offset(60, 13), const Offset(60, 4), outline);
    canvas.drawLine(const Offset(55, 8), const Offset(65, 8), outline);
    canvas.drawLine(const Offset(60, 75), const Offset(60, 91), outline);
    canvas.drawArc(
      const Rect.fromLTRB(50, 64, 70, 87),
      math.pi,
      math.pi,
      false,
      outline,
    );
    canvas.drawRect(
      const Rect.fromLTRB(34, 69, 43, 82),
      Paint()..color = const Color(0xFFF7F0E4),
    );
    canvas.drawRect(
      const Rect.fromLTRB(77, 69, 86, 82),
      Paint()..color = const Color(0xFFF7F0E4),
    );
    canvas.drawLine(const Offset(12, 92), const Offset(108, 92), outline);
    canvas.drawLine(const Offset(23, 97), const Offset(97, 97), fineLine);
  }

  void _drawPond(Canvas canvas) {
    final hill = Path()
      ..moveTo(8, 63)
      ..quadraticBezierTo(38, 35, 67, 62)
      ..quadraticBezierTo(91, 39, 114, 60)
      ..lineTo(114, 80)
      ..lineTo(8, 80)
      ..close();
    canvas.drawPath(hill, Paint()..color = const Color(0xFFE8D6B6));

    final treeTrunk = _stroke(const Color(0xFF927341), 3);
    canvas.drawLine(const Offset(34, 71), const Offset(34, 34), treeTrunk);
    canvas.drawLine(const Offset(34, 46), const Offset(22, 34), treeTrunk);
    canvas.drawLine(const Offset(34, 43), const Offset(45, 29), treeTrunk);
    final leaves = Paint()..color = const Color(0xFFC6A36B);
    for (final center in const [
      Offset(24, 31),
      Offset(34, 24),
      Offset(44, 28),
      Offset(20, 40),
      Offset(46, 39),
    ]) {
      canvas.drawCircle(center, 9, leaves);
      canvas.drawCircle(center, 9, _stroke(const Color(0xFF927341), 1.1));
    }

    final water = Path()
      ..moveTo(8, 76)
      ..quadraticBezierTo(60, 68, 114, 76)
      ..lineTo(114, 92)
      ..lineTo(8, 92)
      ..close();
    canvas.drawPath(water, Paint()..color = const Color(0xFFE1C99F));
    final ripple = _stroke(const Color(0xFF927341), 1.5);
    canvas.drawLine(const Offset(18, 81), const Offset(47, 81), ripple);
    canvas.drawLine(const Offset(59, 78), const Offset(91, 78), ripple);
    canvas.drawLine(const Offset(38, 87), const Offset(75, 87), ripple);
    canvas.drawLine(const Offset(9, 94), const Offset(111, 94), ripple);
  }

  Paint _stroke(Color color, double width) => Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
