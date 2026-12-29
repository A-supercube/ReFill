import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Vector brand mark for ReFill: layered resume sheets with a refill badge.
class ReFillLogo extends StatelessWidget {
  const ReFillLogo({
    super.key,
    this.size = 30,
  });

  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _ReFillLogoPainter(),
      ),
    );
  }
}

class _ReFillLogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final rect = Offset.zero & Size(s, s);
    final badgeRadius = Radius.circular(s * 0.22);

    // Gradient rounded-square teal badge
    final bgPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFF14968A), Color(0xFF0F645E)],
      ).createShader(rect);
    canvas.drawRRect(RRect.fromRectAndRadius(rect, badgeRadius), bgPaint);

    // Back layered sheet
    final backRect = RRect.fromRectAndRadius(
      Rect.fromLTRB(s * 0.21, s * 0.16, s * 0.67, s * 0.74),
      Radius.circular(s * 0.06),
    );
    canvas.drawRRect(backRect, Paint()..color = const Color(0x73FFFFFF));

    // Front resume sheet
    final frontRect = RRect.fromRectAndRadius(
      Rect.fromLTRB(s * 0.27, s * 0.22, s * 0.73, s * 0.80),
      Radius.circular(s * 0.06),
    );
    canvas.drawRRect(frontRect, Paint()..color = Colors.white);

    // Name/header bar
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTRB(s * 0.34, s * 0.32, s * 0.57, s * 0.38),
        Radius.circular(s * 0.025),
      ),
      Paint()..color = const Color(0xFF0F172A),
    );

    // Body lines
    final linePaint = Paint()..color = const Color(0xD90F766E);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTRB(s * 0.34, s * 0.45, s * 0.66, s * 0.49),
        Radius.circular(s * 0.02),
      ),
      linePaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTRB(s * 0.34, s * 0.54, s * 0.62, s * 0.58),
        Radius.circular(s * 0.02),
      ),
      linePaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTRB(s * 0.34, s * 0.63, s * 0.52, s * 0.67),
        Radius.circular(s * 0.02),
      ),
      Paint()..color = const Color(0x990F766E),
    );

    // Circular refill arrow badge
    final center = Offset(s * 0.71, s * 0.73);
    final radius = s * 0.155;
    canvas.drawCircle(
      center,
      radius + s * 0.032,
      Paint()..color = const Color(0xFF0F766E),
    );
    canvas.drawCircle(
      center,
      radius,
      Paint()..color = const Color(0xFF0F172A),
    );

    final arcRadius = radius * 0.54;
    final arcPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.034
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: arcRadius),
      0.65,
      math.pi * 1.55,
      false,
      arcPaint,
    );

    // Small arrowhead pointing along end of arc
    final endAngle = 0.65 + math.pi * 1.55;
    final tipBase = Offset(
      center.dx + arcRadius * math.cos(endAngle),
      center.dy + arcRadius * math.sin(endAngle),
    );
    final arrow = Path()
      ..moveTo(tipBase.dx + radius * 0.24, tipBase.dy + radius * 0.14)
      ..lineTo(tipBase.dx - radius * 0.08, tipBase.dy - radius * 0.24)
      ..lineTo(tipBase.dx - radius * 0.22, tipBase.dy + radius * 0.10)
      ..close();
    canvas.drawPath(arrow, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
