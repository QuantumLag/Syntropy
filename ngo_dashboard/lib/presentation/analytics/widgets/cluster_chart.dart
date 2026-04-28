import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:syntropy/core/theme/app_colors.dart';
import 'package:syntropy/core/constants/app_spacing.dart';
import 'package:syntropy/core/theme/app_text_styles.dart';
import 'package:syntropy/presentation/analytics/widgets/chart_label.dart';

class ClusterDistributionChart extends StatelessWidget {
  const ClusterDistributionChart({super.key});

  @override
  Widget build(BuildContext context) {
    final clusters = [
      ("Health", 8.0, AppColors.clusterHealth),
      ("WASH", 5.0, AppColors.clusterWASH),
      ("Food Sec.", 6.0, AppColors.clusterFood),
      ("Protection", 4.0, AppColors.clusterProtection),
      ("Shelter", 3.0, AppColors.clusterShelter),
      ("Logistics", 2.0, AppColors.clusterLogistics),
    ];

    return Container(
      height: 220,
      padding: EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.backgroundSecondary,
        borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Column(
        children: [
          ChartLabel(
            label: "BY UN CLUSTER",
            icon: Icons.bar_chart_rounded,
            color: AppColors.accentPurple,
          ),
          SizedBox(height: AppSpacing.md),
          Expanded(
            child: BarChart(
              BarChartData(
                alignment: BarChartAlignment.spaceAround,
                maxY: 12,
                barTouchData: BarTouchData(
                  touchTooltipData: BarTouchTooltipData(
                    getTooltipColor: (_) => AppColors.backgroundTertiary,
                    getTooltipItem: (group, _, rod, _) => BarTooltipItem(
                      "${clusters[group.x].$1}\n${rod.toY.toInt()} incidents",
                      AppTextStyles.micro.copyWith(
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                ),
                titlesData: FlTitlesData(
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      getTitlesWidget: (val, _) => Padding(
                        padding: EdgeInsets.only(top: 6),
                        child: Text(
                          clusters[val.toInt()].$1.split(" ").first,
                          style: AppTextStyles.micro,
                        ),
                      ),
                    ),
                  ),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  topTitles: AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  rightTitles: AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                ),
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  horizontalInterval: 3,
                  getDrawingHorizontalLine: (_) => FlLine(
                    color: AppColors.borderSubtle,
                    strokeWidth: 0.5,
                  ),
                ),
                borderData: FlBorderData(show: false),
                barGroups: clusters.asMap().entries.map((e) {
                  return BarChartGroupData(
                    x: e.key,
                    barRods: [
                      BarChartRodData(
                        toY: e.value.$2,
                        color: e.value.$3,
                        width: 20,
                        borderRadius: BorderRadius.only(
                          topLeft: Radius.circular(4),
                          topRight: Radius.circular(4),
                        ),
                        backDrawRodData: BackgroundBarChartRodData(
                          show: true,
                          toY: 12,
                          color: AppColors.backgroundTertiary,
                        ),
                      ),
                    ],
                  );
                }).toList(),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
