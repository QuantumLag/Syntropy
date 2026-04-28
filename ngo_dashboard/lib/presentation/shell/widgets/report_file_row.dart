import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:syntropy/core/models/incident_model.dart';
import 'package:syntropy/core/theme/app_colors.dart';
import 'package:syntropy/core/constants/app_spacing.dart';
import 'package:syntropy/core/theme/app_text_styles.dart';
import 'package:shimmer/shimmer.dart';

class ReportFileRow extends StatelessWidget {
  final ReportFile file;
  const ReportFileRow({super.key, required this.file});

  String _formatDate(DateTime date) {
    final now = DateTime.now();
    if (now.year == date.year && now.month == date.month && now.day == date.day) {
      return 'Today ${DateFormat.Hm().format(date)}';
    } else {
      return DateFormat('dd MMM').format(date);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 52,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          _FileTypeIcon(file: file),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (file.isProcessing)
                  const _ShimmerText()
                else
                  Text(file.name, style: AppTextStyles.bodySmall),
                Text(_formatDate(file.uploadedAt), style: AppTextStyles.micro),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FileTypeIcon extends StatelessWidget {
  final ReportFile file;
  const _FileTypeIcon({required this.file});

  @override
  Widget build(BuildContext context) {
    IconData icon;
    Color color;
    Color iconColor;

    switch (file.fileType) {
      case "pdf":
        color = AppColors.accentRed.withAlpha(38);
        icon = Icons.picture_as_pdf;
        iconColor = AppColors.accentRed;
        break;
      case "image":
        color = AppColors.accentCyan.withAlpha(38);
        icon = Icons.image;
        iconColor = AppColors.accentCyan;
        break;
      case "audio":
        color = AppColors.accentAmber.withAlpha(38);
        icon = Icons.graphic_eq;
        iconColor = AppColors.accentAmber;
        break;
      case "form":
        color = AppColors.accentPurple.withAlpha(38);
        icon = Icons.assignment;
        iconColor = AppColors.accentPurple;
        break;
      default:
        color = Colors.grey;
        icon = Icons.insert_drive_file;
        iconColor = Colors.white;
    }

    return Container(
      width: 32,
      height: 32,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Icon(icon, color: iconColor, size: 16),
    );
  }
}

class _ShimmerText extends StatelessWidget {
  const _ShimmerText();

  @override
  Widget build(BuildContext context) {
    return Shimmer.fromColors(
      baseColor: AppColors.backgroundTertiary,
      highlightColor: AppColors.borderSubtle,
      child: Container(
        height: 12,
        width: 140,
        decoration: BoxDecoration(
          color: AppColors.backgroundTertiary,
          borderRadius: BorderRadius.circular(4),
        ),
      ),
    );
  }
}
