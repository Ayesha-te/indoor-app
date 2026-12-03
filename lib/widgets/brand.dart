import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme.dart';

/// App mark: a glowing cricket ball with a seam, inside a rounded tile.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 56});
  final double size;
  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size * 0.12),
        color: C.primary,
        
      ),
      child: CustomPaint(painter: _BallPainter()),
    );
  }
}

class _BallPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width * 0.27;
    final rect = Rect.fromCircle(center: c, radius: r);
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.4, -0.45),
          colors: [Color(0xFFFF8A7A), Color(0xFFE0362A), Color(0xFF7A1410)],
          stops: [0, 0.45, 1],
        ).createShader(rect),
    );
    final seam = Paint()
      ..color = Colors.white.withValues(alpha: 0.9)
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * 0.022;
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(-math.pi / 5);
    canvas.drawArc(Rect.fromCenter(center: Offset.zero, width: r * 0.9, height: r * 2.0), -math.pi / 2, math.pi, false, seam);
    canvas.restore();
    // Speed streaks.
    final streak = Paint()
      ..color = C.surface
      ..strokeWidth = size.width * 0.035
      ..strokeCap = StrokeCap.round;
    for (var k = 0; k < 3; k++) {
      final y = c.dy - r * 0.5 + k * r * 0.5;
      final x2 = c.dx - r - size.width * 0.06;
      canvas.drawLine(Offset(x2 - size.width * (0.14 - k * 0.03), y + r * 0.25), Offset(x2, y), streak..color = C.surface.withValues(alpha: 0.9 - k * 0.25));
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
