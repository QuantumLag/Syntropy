import 'package:flutter/material.dart';
import 'package:syntropy/core/theme/app_colors.dart';
import 'package:syntropy/core/constants/app_spacing.dart';
import 'package:syntropy/core/theme/app_text_styles.dart';
import 'package:syntropy/presentation/analytics/widgets/chart_label.dart';

class ResponseHeatmap extends StatelessWidget {
  const ResponseHeatmap({super.key});

  Color _heatColor(double intensity) {
    return Color.lerp(
      AppColors.backgroundTertiary,
      AppColors.accentRed,
      intensity,
    )!;
  }

  @override
  Widget build(BuildContext context) {
    final List<String> days = ["M", "T", "W", "T", "F", "S", "S"];
    final List<String> hours = ["00", "03", "06", "09", "12", "15", "18", "21"];

    // 7×8 matrix of intensities 0.0–1.0
    final List<List<double>> data = [
      [0.1, 0.0, 0.2, 0.5, 0.8, 0.6, 0.4, 0.2],
      [0.0, 0.1, 0.3, 0.7, 0.9, 0.7, 0.5, 0.1],
      [0.2, 0.0, 0.1, 0.4, 0.6, 0.8, 0.3, 0.2],
      [0.1, 0.2, 0.4, 0.8, 1.0, 0.9, 0.6, 0.3],
      [0.0, 0.1, 0.2, 0.6, 0.7, 0.5, 0.4, 0.1],
      [0.3, 0.1, 0.0, 0.2, 0.3, 0.4, 0.6, 0.4],
      [0.2, 0.0, 0.1, 0.1, 0.2, 0.3, 0.5, 0.3],
    ];

    return Container(
      padding: EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.backgroundSecondary,
        borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ChartLabel(
            label: "RESPONSE VOLUME HEATMAP",
            icon: Icons.grid_view_rounded,
            color: AppColors.accentAmber,
          ),
          SizedBox(height: AppSpacing.lg),

          // Hour labels row
          Row(
            children: [
              SizedBox(width: 20), // offset for day labels
              ...hours.map(
                (h) => Expanded(
                  child: Text(
                    h,
                    style: AppTextStyles.micro,
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: 6),

          // Grid rows
          ...data.asMap().entries.map((entry) {
            return Padding(
              padding: EdgeInsets.only(bottom: 4),
              child: Row(
                children: [
                  SizedBox(
                    width: 20,
                    child: Text(
                      days[entry.key],
                      style: AppTextStyles.micro,
                    ),
                  ),
                  ...entry.value.map(
                    (intensity) => Expanded(
                      child: Container(
                        height: 20,
                        margin: EdgeInsets.symmetric(horizontal: 1),
                        decoration: BoxDecoration(
                          color: _heatColor(intensity),
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),

          SizedBox(height: AppSpacing.md),

          // Legend
          Row(
            children: [
              Text("Low", style: AppTextStyles.micro),
              SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Row(
                  children: List.generate(
                    5,
                    (i) => Expanded(
                      child: Container(
                        height: 6,
                        margin: EdgeInsets.symmetric(horizontal: 1),
                        decoration: BoxDecoration(
                          color: _heatColor(i / 4),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              SizedBox(width: AppSpacing.sm),
              Text("High", style: AppTextStyles.micro),
            ],
          ),
        ],
      ),
    );
  }
}
