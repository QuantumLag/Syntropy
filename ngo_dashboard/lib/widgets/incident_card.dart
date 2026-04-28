import 'package:flutter/material.dart';
import 'package:syntropy/core/theme/app_colors.dart';
import 'mira_gauge.dart';

class IncidentCard extends StatelessWidget {
  final Map<String, dynamic> report;
  final bool isSelected;
  final VoidCallback onTap;

  const IncidentCard({
    super.key,
    required this.report,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    // Robust data extraction with defaults
    final double priorityVal = (report['priority_score'] ?? 5).toDouble();
    // un_cluster is the RAG-derived cluster; fall back to legacy 'category'
    final String clusterLabel =
        (report['un_cluster'] ?? report['category'] ?? 'General').toString();
    final String location =
        (report['location'] ?? 'Unknown Location').toString();
    final String transcription =
        (report['raw_transcription'] ?? '').toString();
    final String status =
        (report['status'] ?? 'pending_review').toString();

    // New 0-10 scale thresholds per spec
    Color priorityColor;
    if (priorityVal >= 8.0) {
      priorityColor = AppColors.priorityP1;        // Red   – critical
    } else if (priorityVal >= 6.0) {
      priorityColor = AppColors.priorityP2;       // Orange – high
    } else if (priorityVal >= 4.0) {
      priorityColor = AppColors.priorityP3; // Yellow – moderate (Tailwind yellow-500)
    } else {
      priorityColor = AppColors.priorityP5;        // Green  – low
    }

    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: isSelected
            ? AppColors.backgroundSecondary
            : AppColors.backgroundSecondary.withAlpha(102),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isSelected
              ? priorityColor
              : AppColors.borderSubtle.withAlpha(128),
          width: isSelected ? 2 : 1,
        ),
        boxShadow: isSelected
            ? [
                BoxShadow(
                  color: priorityColor.withValues(alpha: 0.2),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ]
            : [],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          hoverColor: AppColors.accentGreen.withAlpha(13),
          child: Padding(
            padding: const EdgeInsets.all(20.0),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          clusterLabel.toUpperCase(),
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.5,
                            fontSize: 10,
                            color: isSelected
                                ? AppColors.textPrimary
                                : AppColors.textSecondary,
                          ),
                        ),
                      ),
                      MiraGauge(score: priorityVal),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.location_on_rounded,
                          size: 16,
                          color: priorityColor.withAlpha(179)),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          location,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    transcription,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.4,
                      color: AppColors.textSecondary.withAlpha(230),
                    ),
                  ),
                  const SizedBox(height: 16),
                  _buildStatusRow(status),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStatusRow(String status) {
    final bool isPending = status == 'pending_review';
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: isPending
                ? AppColors.backgroundTertiary
                : AppColors.accentGreen.withAlpha(26),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            status.replaceAll('_', ' ').toUpperCase(),
            style: TextStyle(
              fontSize: 9,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.5,
              color: isPending ? AppColors.textSecondary : AppColors.accentGreen,
            ),
          ),
        ),
        const Spacer(),
        Icon(
          Icons.arrow_forward_ios_rounded,
          size: 12,
          color: AppColors.textSecondary.withAlpha(102),
        ),
      ],
    );
  }
}
