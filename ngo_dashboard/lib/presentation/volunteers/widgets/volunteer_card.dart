import 'package:flutter/material.dart';
import 'package:syntropy/core/models/incident_model.dart';
import 'package:syntropy/core/theme/app_colors.dart';
import 'package:syntropy/core/constants/app_spacing.dart';
import 'package:syntropy/core/theme/app_text_styles.dart';

Color _avatarBg(VolunteerModel v) {
  if (v.isAvailable) {
    return AppColors.accentGreen.withAlpha(31);
  } else if (v.activeDeployments > 0) {
    return AppColors.accentRed.withAlpha(31);
  } else {
    return AppColors.backgroundTertiary;
  }
}

Color _avatarBorder(VolunteerModel v) {
  if (v.isAvailable) {
    return AppColors.accentGreen;
  } else if (v.activeDeployments > 0) {
    return AppColors.accentRed;
  } else {
    return AppColors.borderSubtle;
  }
}

class VolunteerListCard extends StatelessWidget {
  final VolunteerModel volunteer;

  const VolunteerListCard({
    super.key,
    required this.volunteer,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: EdgeInsets.only(bottom: AppSpacing.md),
      padding: EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.backgroundSecondary,
        borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Column(
        children: [
          Row(
            children: [
              // Avatar
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _avatarBg(volunteer),
                  border: Border.all(
                    color: _avatarBorder(volunteer),
                    width: 2,
                  ),
                ),
                child: Center(
                  child: Text(
                    volunteer.initials,
                    style: AppTextStyles.scoreMD.copyWith(
                      color: _avatarBorder(volunteer),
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
                    Text(
                      volunteer.name,
                      style: AppTextStyles.body.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    SizedBox(height: 6),
                    Wrap(
                      spacing: 4,
                      runSpacing: 4,
                      children: volunteer.skills
                          .map(
                            (s) => Container(
                              padding: EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.backgroundTertiary,
                                borderRadius: BorderRadius.circular(4),
                                border:
                                    Border.all(color: AppColors.borderSubtle),
                              ),
                              child: Text(s, style: AppTextStyles.micro),
                            ),
                          )
                          .toList(),
                    ),
                  ],
                ),
              ),

              SizedBox(width: AppSpacing.md),

              // Right column: distance + workload dots
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    "${volunteer.distanceKm.toStringAsFixed(1)} km",
                    style: AppTextStyles.scoreMD.copyWith(
                      color: AppColors.accentCyan,
                    ),
                  ),
                  Text("from HQ", style: AppTextStyles.micro),
                  SizedBox(height: AppSpacing.sm),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: List.generate(
                      3,
                      (i) => Container(
                        width: 10,
                        height: 10,
                        margin: EdgeInsets.only(left: 4),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: i < volunteer.activeDeployments
                              ? AppColors.accentRed
                              : AppColors.backgroundTertiary,
                          border: Border.all(
                            color: i < volunteer.activeDeployments
                                ? AppColors.accentRed
                                : AppColors.borderSubtle,
                            width: 1,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),

          SizedBox(height: AppSpacing.md),

          // Workload bar
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    "WORKLOAD",
                    style: AppTextStyles.label,
                  ),
                  Spacer(),
                  Text(
                    "${volunteer.activeDeployments}/3",
                    style: AppTextStyles.scoreSM,
                  ),
                ],
              ),
              SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(2),
                child: LinearProgressIndicator(
                  value: volunteer.activeDeployments / 3,
                  minHeight: 4,
                  backgroundColor: AppColors.backgroundTertiary,
                  valueColor: AlwaysStoppedAnimation(
                    volunteer.activeDeployments == 3
                        ? AppColors.accentRed
                        : volunteer.activeDeployments == 2
                            ? AppColors.accentAmber
                            : AppColors.accentGreen,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
