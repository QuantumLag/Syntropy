import 'package:flutter/material.dart';
import 'package:syntropy/core/constants/app_spacing.dart';
import 'package:syntropy/core/models/incident_model.dart';
import 'package:syntropy/core/theme/app_colors.dart';
import 'package:syntropy/core/theme/app_text_styles.dart';

class SphereCheckTile extends StatelessWidget {
  final SphereCheck check;

  const SphereCheckTile({super.key, required this.check});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 20,
            height: 20,
            decoration: BoxDecoration(
              color: check.isCompliant
                  ? AppColors.accentGreen.withAlpha(38)
                  : AppColors.accentRed.withAlpha(38),
              shape: BoxShape.circle,
            ),
            child: Icon(
              check.isCompliant
                  ? Icons.check_rounded
                  : Icons.warning_amber_rounded,
              size: 12,
              color: check.isCompliant
                  ? AppColors.accentGreen
                  : AppColors.accentRed,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(check.standard, style: AppTextStyles.bodySmall),
                if (!check.isCompliant && check.gap != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      check.gap!,
                      style: AppTextStyles.caption
                          .copyWith(color: AppColors.accentRed),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
