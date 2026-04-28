import 'package:flutter/material.dart';
import 'package:syntropy/core/theme/app_text_styles.dart';

class ChartLabel extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;

  const ChartLabel({
    super.key,
    required this.label,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 14, color: color),
        SizedBox(width: 6),
        Text(
          label,
          style: AppTextStyles.label.copyWith(color: color),
        ),
      ],
    );
  }
}
