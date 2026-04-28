import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:syntropy/core/models/incident_model.dart';
import 'package:syntropy/core/theme/app_colors.dart';

class PBadgePainter extends CustomPainter {
  final PriorityLevel priority;
  final double strokeWidth;

  PBadgePainter({required this.priority, this.strokeWidth = 4.0});

  @override
  void paint(Canvas canvas, Size size) {
    final Paint bgPaint = Paint()
      ..color = AppColors.borderSubtle
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke;

    final Paint fgPaint = Paint()
      ..color = priority.color
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    final Rect rect = Rect.fromLTWH(
        strokeWidth / 2, strokeWidth / 2, size.width - strokeWidth, size.height * 2 - strokeWidth);

    canvas.drawArc(rect, 3.14159, 3.14159, false, bgPaint);
    canvas.drawArc(rect, 3.14159, 3.14159, false, fgPaint);

    final textStyle = TextStyle(
      color: priority.color,
      fontSize: 11,
      fontWeight: FontWeight.w600,
      fontFamily: 'JetBrains Mono',
    );
    final textSpan = TextSpan(
      text: priority.label,
      style: textStyle,
    );
    final textPainter = TextPainter(
      text: textSpan,
      textAlign: TextAlign.center,
      textDirection: ui.TextDirection.ltr,
    );
    textPainter.layout(
      minWidth: 0,
      maxWidth: size.width,
    );
    final xCenter = (size.width - textPainter.width) / 2;
    final yCenter = (size.height - textPainter.height) / 2;
    textPainter.paint(canvas, Offset(xCenter, yCenter));
  }

  @override
  bool shouldRepaint(covariant PBadgePainter oldDelegate) {
    return oldDelegate.priority != priority;
  }
}

class PBadgeWidget extends StatelessWidget {
  final PriorityLevel priority;

  const PBadgeWidget({super.key, required this.priority});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 52,
      height: 30,
      child: CustomPaint(
        painter: PBadgePainter(priority: priority),
      ),
    );
  }
}
