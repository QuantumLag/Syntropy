import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class MiraGauge extends StatelessWidget {
  final double score; // 0 to 10
  const MiraGauge({super.key, required this.score});

  @override
  Widget build(BuildContext context) {
    int phase = 1;
    Color phaseColor = AppTheme.stable;
    if (score >= 8) { phase = 5; phaseColor = AppTheme.urgent; }
    else if (score >= 6) { phase = 4; phaseColor = AppTheme.warning; }
    else if (score >= 4) { phase = 3; phaseColor = const Color(0xFFEAB308); }
    else if (score >= 2) { phase = 2; phaseColor = Colors.lightGreen; }

    return SizedBox(
      width: 48,
      height: 24,
      child: CustomPaint(
        painter: _GaugePainter(score, phaseColor),
        child: Align(
          alignment: Alignment.bottomCenter,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 2),
            child: Text(
              'P$phase',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.bold,
                color: phaseColor,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GaugePainter extends CustomPainter {
  final double score;
  final Color activeColor;
  _GaugePainter(this.score, this.activeColor);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;

    final rect = Rect.fromLTRB(0, 0, size.width, size.height * 2);
    
    // Background arc
    paint.color = AppTheme.border.withValues(alpha: 0.5);
    canvas.drawArc(rect, math.pi, math.pi, false, paint);

    // Foreground arc with gradient
    final sweepAngle = math.pi * (score / 10.0);
    paint.shader = SweepGradient(
      colors: [
        Colors.green,
        Colors.yellow,
        Colors.orange,
        Colors.red,
      ],
      stops: [0.0, 0.4, 0.7, 1.0],
      startAngle: math.pi,
      endAngle: math.pi * 2,
    ).createShader(rect);
    
    canvas.drawArc(rect, math.pi, sweepAngle, false, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
