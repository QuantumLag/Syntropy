import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/models/incident_model.dart';

class FileGridCard extends StatelessWidget {
  final ReportFile file;

  const FileGridCard({
    super.key,
    required this.file,
  });

  Color _tintColor(String fileType) {
    switch (fileType.toLowerCase()) {
      case 'pdf':
        return AppColors.accentRed.withAlpha(31);
      case 'image':
        return AppColors.accentCyan.withAlpha(31);
      case 'audio':
        return AppColors.accentAmber.withAlpha(31);
      case 'form':
        return AppColors.accentPurple.withAlpha(31);
      default:
        return AppColors.backgroundTertiary;
    }
  }

  String _formatDate(DateTime dt) {
    final now = DateTime.now();
    if (dt.year == now.year &&
        dt.month == now.month &&
        dt.day == now.day) {
      return "Today ${DateFormat('HH:mm').format(dt)}";
    } else {
      return DateFormat('dd MMM').format(dt);
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {},
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.backgroundSecondary,
          borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
          border: Border.all(color: AppColors.borderSubtle, width: 1),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 3,
              child: Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  color: _tintColor(file.fileType),
                  borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(AppSpacing.cardRadius),
                    topRight: Radius.circular(AppSpacing.cardRadius),
                  ),
                ),
                child: file.isProcessing
                    ? _ProcessingOverlay()
                    : _FileTypePreview(fileType: file.fileType),
              ),
            ),
            Expanded(
              flex: 2,
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.sm,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      file.name,
                      style: AppTextStyles.bodySmall
                          .copyWith(fontWeight: FontWeight.w600),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      _formatDate(file.uploadedAt),
                      style: AppTextStyles.micro,
                    ),
                    if (file.linkedIncidentId != null) ...[
                      const SizedBox(height: 4),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.accentCyan.withAlpha(31),
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(
                            color: AppColors.accentCyan.withAlpha(102),
                            width: 1,
                          ),
                        ),
                        child: Text(
                          file.linkedIncidentId!,
                          style: AppTextStyles.micro.copyWith(
                            color: AppColors.accentCyan,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FileTypePreview extends StatelessWidget {
  final String fileType;

  const _FileTypePreview({
    super.key,
    required this.fileType,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildIcon(),
          const SizedBox(height: 6),
          _buildLabel(),
        ],
      ),
    );
  }

  Widget _buildIcon() {
    late final IconData icon;
    late final Color color;
    if (fileType.toLowerCase() == 'pdf') {
      icon = Icons.picture_as_pdf;
      color = AppColors.accentRed;
    } else if (fileType.toLowerCase() == 'image') {
      icon = Icons.image_outlined;
      color = AppColors.accentCyan;
    } else if (fileType.toLowerCase() == 'audio') {
      icon = Icons.graphic_eq;
      color = AppColors.accentAmber;
    } else if (fileType.toLowerCase() == 'form') {
      icon = Icons.assignment_outlined;
      color = AppColors.accentPurple;
    } else {
      icon = Icons.insert_drive_file_outlined;
      color = AppColors.textMuted;
    }
    return Icon(icon, size: 32, color: color);
  }

  Widget _buildLabel() {
    late final Color color;
    if (fileType.toLowerCase() == 'pdf') {
      color = AppColors.accentRed;
    } else if (fileType.toLowerCase() == 'image') {
      color = AppColors.accentCyan;
    } else if (fileType.toLowerCase() == 'audio') {
      color = AppColors.accentAmber;
    } else if (fileType.toLowerCase() == 'form') {
      color = AppColors.accentPurple;
    } else {
      color = AppColors.textMuted;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withAlpha(38),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: color.withAlpha(102), width: 1),
      ),
      child: Text(
        fileType.toUpperCase(),
        style: AppTextStyles.micro.copyWith(
          color: color,
          fontWeight: FontWeight.w600,
          letterSpacing: 1.0,
        ),
      ),
    );
  }
}

class _ProcessingOverlay extends StatefulWidget {
  const _ProcessingOverlay({super.key});

  @override
  State<_ProcessingOverlay> createState() => _ProcessingOverlayState();
}

class _ProcessingOverlayState extends State<_ProcessingOverlay>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 900),
      vsync: this,
    )..repeat(reverse: true);
    _animation = Tween(begin: 0.4, end: 1.0).animate(_controller);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _animation,
      child: _buildProcessingContent(),
    );
  }

  Widget _buildProcessingContent() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: AppColors.accentAmber,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            "Processing...",
            style: AppTextStyles.micro.copyWith(
              color: AppColors.accentAmber,
            ),
          ),
        ],
      ),
    );
  }
}
