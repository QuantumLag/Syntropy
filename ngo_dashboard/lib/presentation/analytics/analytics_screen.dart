import 'package:flutter/material.dart';
import 'package:syntropy/core/theme/app_colors.dart';
import 'package:syntropy/core/constants/app_spacing.dart';
import 'package:syntropy/core/theme/app_text_styles.dart';
import 'package:syntropy/presentation/analytics/widgets/stat_card.dart';
import 'package:syntropy/presentation/analytics/widgets/trend_chart.dart';
import 'package:syntropy/presentation/analytics/widgets/cluster_chart.dart';
import 'package:syntropy/presentation/analytics/widgets/heatmap_grid.dart';

class AnalyticsScreen extends StatelessWidget {
  const AnalyticsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // ── Top bar
        Container(
          height: 64,
          padding: EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          color: AppColors.backgroundSecondary,
          child: Row(
            children: [
              Icon(
                Icons.bar_chart_rounded,
                color: AppColors.accentCyan,
                size: 20,
              ),
              SizedBox(width: AppSpacing.sm),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text("Analytics", style: AppTextStyles.h3),
                  Text(
                    "Last 7 days · all clusters",
                    style: AppTextStyles.micro,
                  ),
                ],
              ),
              Spacer(),
              Container(
                padding: EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: AppColors.backgroundTertiary,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: AppColors.borderSubtle),
                ),
                child: Row(
                  children: [
                    Text(
                      "This week",
                      style: AppTextStyles.bodySmall,
                    ),
                    SizedBox(width: 4),
                    Icon(
                      Icons.keyboard_arrow_down,
                      size: 16,
                      color: AppColors.textMuted,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        // ── Scrollable content
        Expanded(
          child: SingleChildScrollView(
            padding: EdgeInsets.all(AppSpacing.lg),
            child: Column(
              children: [
                // Stat cards 2×2 grid
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: NeverScrollableScrollPhysics(),
                  crossAxisSpacing: AppSpacing.md,
                  mainAxisSpacing: AppSpacing.md,
                  childAspectRatio: 1.5,
                  children: [
                    StatCard(
                      label: "Active incidents",
                      value: "12",
                      unit: "",
                      accentColor: AppColors.accentRed,
                      icon: Icons.warning_amber_rounded,
                      trend: "+3 since yesterday",
                    ),
                    StatCard(
                      label: "Deployed teams",
                      value: "4",
                      unit: "",
                      accentColor: AppColors.accentGreen,
                      icon: Icons.groups_rounded,
                      trend: "2 returning today",
                    ),
                    StatCard(
                      label: "Avg response",
                      value: "18",
                      unit: "min",
                      accentColor: AppColors.accentAmber,
                      icon: Icons.timer_outlined,
                      trend: "-4 min vs last week",
                    ),
                    StatCard(
                      label: "Reports processed",
                      value: "47",
                      unit: "",
                      accentColor: AppColors.accentCyan,
                      icon: Icons.task_alt_rounded,
                      trend: "+12 this week",
                    ),
                  ],
                ),

                SizedBox(height: AppSpacing.lg),
                IncidentTrendChart(),

                SizedBox(height: AppSpacing.lg),
                ClusterDistributionChart(),

                SizedBox(height: AppSpacing.lg),
                ResponseHeatmap(),

                SizedBox(height: AppSpacing.xxxl),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
