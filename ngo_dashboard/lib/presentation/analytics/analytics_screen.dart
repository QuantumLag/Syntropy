import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:syntropy/core/models/incident_model.dart';
import 'package:syntropy/core/theme/app_colors.dart';
import 'package:syntropy/core/theme/app_text_styles.dart';
import 'package:syntropy/presentation/common/ui.dart';

const _days = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"];

class AnalyticsScreen extends StatelessWidget {
  final List<IncidentModel> incidents;
  final List<ReportFile> files;
  final List<VolunteerModel> volunteers;

  const AnalyticsScreen(
      {super.key, required this.incidents, required this.files, required this.volunteers});

  @override
  Widget build(BuildContext context) {
    int count(bool Function(IncidentModel) test) => incidents.where(test).length;
    final critical = count(
        (i) => i.priority == PriorityLevel.p1 && i.status != IncidentStatus.resolved);
    final stats = [
      ("Need a team", count((i) => i.status == IncidentStatus.active), "$critical critical and unresolved"),
      (
        "Teams deployed",
        count((i) => i.status == IncidentStatus.deployed),
        "${volunteers.where((v) => v.activeDeployments > 0).length} volunteers on missions"
      ),
      ("Resolved", count((i) => i.status == IncidentStatus.resolved), "of ${incidents.length} incidents"),
      (
        "Volunteers free",
        volunteers.where((v) => v.isAvailable).length,
        "of ${volunteers.length} registered"
      ),
    ];

    return LayoutBuilder(builder: (context, box) {
      final wide = box.maxWidth > 900;
      final trend = _ChartPanel("Incidents reported, last 7 days", SizedBox(height: 200, child: _Trend(incidents)));
      final clusters = _ChartPanel("Incidents by need", _Clusters(incidents));
      return ListView(padding: const EdgeInsets.all(24), children: [
        Text("Analytics", style: AppTextStyles.h1),
        const SizedBox(height: 16),
        GridView(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: wide ? 4 : 2,
              mainAxisExtent: 128,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12),
          children: [
            for (final (label, value, detail) in stats)
              Panel(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(label, style: AppTextStyles.label),
                  const SizedBox(height: 4),
                  Text("$value", style: AppTextStyles.figure),
                  const Spacer(),
                  Text(detail,
                      maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTextStyles.micro),
                ]),
              ),
          ],
        ),
        const SizedBox(height: 12),
        if (wide)
          IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Expanded(child: trend),
              const SizedBox(width: 12),
              Expanded(child: clusters),
            ]),
          )
        else ...[trend, const SizedBox(height: 12), clusters],
        const SizedBox(height: 12),
        _ChartPanel("When incidents are reported", _Heatmap(incidents)),
      ]);
    });
  }
}

class _ChartPanel extends StatelessWidget {
  final String title;
  final Widget child;
  const _ChartPanel(this.title, this.child);

  @override
  Widget build(BuildContext context) => Panel(
        child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [Text(title, style: AppTextStyles.h3), const SizedBox(height: 16), child]),
      );
}

class _Trend extends StatelessWidget {
  final List<IncidentModel> incidents;
  const _Trend(this.incidents);

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final days = [for (var k = 6; k >= 0; k--) DateTime(now.year, now.month, now.day - k)];
    final counts = [
      for (final d in days)
        incidents.where((i) => DateUtils.isSameDay(i.reportedAt, d)).length
    ];
    final peak = counts.reduce((a, b) => a > b ? a : b);
    final step = (peak / 4).ceil().clamp(1, 1000);
    const hidden = AxisTitles(sideTitles: SideTitles(showTitles: false));
    return BarChart(BarChartData(
      maxY: (step * ((peak / step).ceil() + 1)).toDouble(),
      borderData: FlBorderData(show: false),
      gridData: FlGridData(
          drawVerticalLine: false,
          horizontalInterval: step.toDouble(),
          getDrawingHorizontalLine: (_) =>
              const FlLine(color: AppColors.borderSubtle, strokeWidth: 1)),
      titlesData: FlTitlesData(
        topTitles: hidden,
        rightTitles: hidden,
        leftTitles: AxisTitles(
            sideTitles: SideTitles(
                showTitles: true,
                interval: step.toDouble(),
                reservedSize: 26,
                getTitlesWidget: (v, _) => Text("${v.toInt()}", style: AppTextStyles.micro))),
        bottomTitles: AxisTitles(
            sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 26,
                getTitlesWidget: (v, _) => Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(v == 6 ? "Today" : _days[days[v.toInt()].weekday - 1],
                        style: AppTextStyles.micro)))),
      ),
      barTouchData: BarTouchData(
          touchTooltipData: BarTouchTooltipData(
              getTooltipColor: (_) => AppColors.textPrimary,
              getTooltipItem: (g, _, _, _) => BarTooltipItem(
                  "${counts[g.x]} reported", AppTextStyles.micro.copyWith(color: Colors.white)))),
      barGroups: [
        for (final (k, c) in counts.indexed)
          BarChartGroupData(x: k, barRods: [
            BarChartRodData(
                toY: c.toDouble(),
                width: 22,
                color: AppColors.accent,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(4)))
          ]),
      ],
    ));
  }
}

class _Clusters extends StatelessWidget {
  final List<IncidentModel> incidents;
  const _Clusters(this.incidents);

  @override
  Widget build(BuildContext context) {
    final rows = [
      for (final c in UNCluster.values) (c, incidents.where((i) => i.cluster == c).length)
    ]..sort((a, b) => b.$2.compareTo(a.$2));
    final peak = rows.first.$2 == 0 ? 1 : rows.first.$2;
    return Column(children: [
      for (final (c, n) in rows)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(children: [
            SizedBox(width: 104, child: Text(c.label, style: AppTextStyles.bodySmall)),
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: FractionallySizedBox(
                  widthFactor: n / peak,
                  child: Container(
                      height: 14,
                      decoration: const BoxDecoration(
                          color: AppColors.accent,
                          borderRadius: BorderRadius.horizontal(right: Radius.circular(4)))),
                ),
              ),
            ),
            SizedBox(
                width: 32,
                child: Text("$n", textAlign: TextAlign.right, style: AppTextStyles.label)),
          ]),
        ),
    ]);
  }
}

class _Heatmap extends StatelessWidget {
  final List<IncidentModel> incidents;
  const _Heatmap(this.incidents);

  @override
  Widget build(BuildContext context) {
    final grid = List.generate(7, (_) => List.filled(8, 0));
    for (final i in incidents) {
      grid[i.reportedAt.weekday - 1][i.reportedAt.hour ~/ 3]++;
    }
    final peak = grid.expand((r) => r).fold(1, (a, b) => a > b ? a : b);
    Color shade(int n) => n == 0
        ? AppColors.backgroundTertiary
        : Color.lerp(const Color(0xFFA9D0CB), AppColors.accent, peak == 1 ? 1 : (n - 1) / (peak - 1))!;
    String hours(int h) => "${(h * 3).toString().padLeft(2, '0')}:00";
    return Column(children: [
      for (final (d, row) in grid.indexed)
        Row(children: [
          SizedBox(width: 36, child: Text(_days[d], style: AppTextStyles.micro)),
          for (final (h, n) in row.indexed)
            Expanded(
              child: Tooltip(
                message: "${_days[d]} from ${hours(h)}: $n",
                child: Container(
                    height: 24,
                    margin: const EdgeInsets.all(1),
                    decoration:
                        BoxDecoration(color: shade(n), borderRadius: BorderRadius.circular(3))),
              ),
            ),
        ]),
      const SizedBox(height: 4),
      Row(children: [
        const SizedBox(width: 36),
        for (var h = 0; h < 8; h++)
          Expanded(
              child: Text((h * 3).toString().padLeft(2, '0'),
                  textAlign: TextAlign.center, style: AppTextStyles.micro)),
      ]),
      const SizedBox(height: 8),
      Text("Darker means more reports. Columns are three-hour blocks, starting at midnight.",
          style: AppTextStyles.micro),
    ]);
  }
}
