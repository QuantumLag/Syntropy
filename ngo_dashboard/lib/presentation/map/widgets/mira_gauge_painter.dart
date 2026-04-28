import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:syntropy/core/models/incident_model.dart';
import 'package:syntropy/core/theme/app_colors.dart';
import 'package:syntropy/core/theme/app_text_styles.dart';

class MiraGaugePainter extends CustomPainter {
  final double score;
  final double animatedScore;
  final double severityScore;
  final double urgencyScore;
  final double vulnerabilityScore;

  MiraGaugePainter({
    required this.score,
    required this.animatedScore,
    required this.severityScore,
    required this.urgencyScore,
    required this.vulnerabilityScore,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height * 0.62);
    final radius = size.width * 0.38;
    const startAngle = 200 * math.pi / 180;
    const sweepAngle = 220 * math.pi / 180;

    // Background arc
    final bgPaint = Paint()
      ..color = AppColors.borderSubtle
      ..style = PaintingStyle.stroke
      ..strokeWidth = 14
      ..strokeCap = StrokeCap.round;

    final rect = Rect.fromCircle(center: center, radius: radius);
    canvas.drawArc(rect, startAngle, sweepAngle, false, bgPaint);

    // Foreground arc with color interpolation
    final arcColor = _interpolateColor(animatedScore);
    final fgPaint = Paint()
      ..color = arcColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 14
      ..strokeCap = StrokeCap.round;

    final arcSweep = (animatedScore / 100) * sweepAngle;
    canvas.drawArc(rect, startAngle, arcSweep, false, fgPaint);

    // Score text (center of arc)
    final scoreTextStyle = TextStyle(
      fontFamily: 'JetBrains Mono',
      fontSize: 36,
      fontWeight: FontWeight.w700,
      color: arcColor,
    );
    final scoreText = score.toInt().toString();
    _drawText(canvas, scoreText, scoreTextStyle,
        Offset(center.dx, center.dy - radius * 0.1));

    // "/100" text
    final unitStyle = AppTextStyles.caption;
    _drawText(canvas, "/100", unitStyle,
        Offset(center.dx, center.dy - radius * 0.1 + 36));

    // Phase label
    final phaseStyle = AppTextStyles.scoreSM.copyWith(color: arcColor);
    const phaseText = "PHASE 3 — CRITICAL";
    _drawText(canvas, phaseText, phaseStyle,
        Offset(center.dx, center.dy - radius * 0.1 + 56));
  }

  Color _interpolateColor(double value) {
    if (value <= 40) {
      return Color.lerp(AppColors.accentRed, AppColors.accentAmber,
          (value - 0) / (40 - 0))!;
    } else if (value <= 70) {
      return Color.lerp(AppColors.accentAmber, AppColors.accentGreen,
          (value - 40) / (70 - 40))!;
    } else {
      return AppColors.accentGreen;
    }
  }

  void _drawText(Canvas canvas, String text, TextStyle style, Offset offset) {
    final textPainter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: ui.TextDirection.ltr,
      textAlign: TextAlign.center,
    );
    textPainter.layout();
    textPainter.paint(canvas, offset - Offset(textPainter.width / 2, 0));
  }

  @override
  bool shouldRepaint(MiraGaugePainter oldDelegate) => true;
}

class MiraGauge extends StatefulWidget {
  final IncidentModel incident;

  const MiraGauge({super.key, required this.incident});

  @override
  State<MiraGauge> createState() => _MiraGaugeState();
}

class _MiraGaugeState extends State<MiraGauge>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    final curved = CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic);
    _animation = Tween<double>(begin: 0, end: widget.incident.miraScore)
        .animate(curved);
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 180,
      child: AnimatedBuilder(
        animation: _animation,
        builder: (context, _) {
          return CustomPaint(
            painter: MiraGaugePainter(
              score: widget.incident.miraScore,
              animatedScore: _animation.value,
              severityScore: widget.incident.severityScore,
              urgencyScore: widget.incident.urgencyScore,
              vulnerabilityScore: widget.incident.vulnerabilityScore,
            ),
          );
        },
      ),
    );
  }
}
