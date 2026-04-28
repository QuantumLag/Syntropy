import 'package:flutter/material.dart';
import 'package:syntropy/core/constants/app_spacing.dart';
import 'package:syntropy/core/models/incident_model.dart';
import 'package:syntropy/core/theme/app_colors.dart';
import 'package:syntropy/core/theme/app_text_styles.dart';

class VolunteerTeamCard extends StatelessWidget {
  final VolunteerModel volunteer;

  const VolunteerTeamCard({super.key, required this.volunteer});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: EdgeInsets.only(bottom: AppSpacing.sm),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
        child: Container(
          padding: EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: AppColors.backgroundPrimary,
            border: Border(
              left: BorderSide(
                color: volunteer.isLead
                    ? AppColors.accentCyan
                    : AppColors.borderSubtle,
                width: 3,
              ),
              top: const BorderSide(color: AppColors.borderSubtle, width: 1),
              right: const BorderSide(color: AppColors.borderSubtle, width: 1),
              bottom: const BorderSide(color: AppColors.borderSubtle, width: 1),
            ),
          ),
          child: Row(
            children: [
          // Avatar circle
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: volunteer.isLead
                  ? AppColors.accentCyan.withAlpha(38)
                  : AppColors.backgroundTertiary,
              shape: BoxShape.circle,
              border: Border.all(
                color: volunteer.isLead
                    ? AppColors.accentCyan
                    : AppColors.borderSubtle,
                width: 1,
              ),
            ),
            child: Center(
              child: Text(
                volunteer.initials,
                style: AppTextStyles.scoreSM.copyWith(
                  color: volunteer.isLead
                      ? AppColors.accentCyan
                      : AppColors.textSecondary,
                ),
              ),
            ),
          ),
          SizedBox(width: AppSpacing.md),
          // Name + skills
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      volunteer.name,
                      style: AppTextStyles.bodySmall
                          .copyWith(fontWeight: FontWeight.w600),
                    ),
                    SizedBox(width: AppSpacing.sm),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: volunteer.isLead
                            ? AppColors.accentCyan.withAlpha(38)
                            : AppColors.backgroundTertiary,
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(
                          color: volunteer.isLead
                              ? AppColors.accentCyan
                              : AppColors.borderSubtle,
                          width: 1,
                        ),
                      ),
                      child: Text(
                        volunteer.isLead ? "LEAD" : "SUPPORT",
                        style: AppTextStyles.micro.copyWith(
                          color: volunteer.isLead
                              ? AppColors.accentCyan
                              : AppColors.textMuted,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 4,
                  children: volunteer.skills
                      .map(
                        (s) => Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppColors.backgroundTertiary,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(s, style: AppTextStyles.micro),
                        ),
                      )
                      .toList(),
                ),
              ],
            ),
          ),
          SizedBox(width: AppSpacing.sm),
          // Distance chip
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                "${volunteer.distanceKm.toStringAsFixed(1)} km",
                style: AppTextStyles.scoreSM
                    .copyWith(color: AppColors.accentCyan),
              ),
              Text("away", style: AppTextStyles.micro),
            ],
          ),
        ],
      ),
        ),
      ),
    );
  }
}
