import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/constants/app_spacing.dart';

class UploadZone extends StatefulWidget {
  final ValueChanged<String> onFileSelected;

  const UploadZone({
    super.key,
    required this.onFileSelected,
  });

  @override
  State<UploadZone> createState() => _UploadZoneState();
}

class _UploadZoneState extends State<UploadZone> {
  String? _selectedFileName;
  String? _selectedFileSize;

  Future<void> _pickFile() async {
    final result = await FilePicker.platform.pickFiles();
    if (result != null) {
      final file = result.files.single;
      setState(() {
        _selectedFileName = file.name;
        final bytes = file.size;
        _selectedFileSize = bytes > 1024 * 1024
            ? "${(bytes / 1024 / 1024).toStringAsFixed(1)} MB"
            : "${(bytes / 1024).toStringAsFixed(0)} KB";
      });
      widget.onFileSelected(file.name);
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: _pickFile,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        height: 140,
        decoration: BoxDecoration(
          color: _selectedFileName != null
              ? AppColors.accentCyan.withAlpha(15)
              : AppColors.backgroundTertiary,
          borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
          border: Border.all(
            color: _selectedFileName != null
                ? AppColors.accentCyan
                : AppColors.borderSubtle,
            width: 1.5,
          ),
        ),
        child: _selectedFileName != null
            ? _SelectedFileDisplay(
                name: _selectedFileName!,
                size: _selectedFileSize ?? "",
                onRemove: () => setState(() {
                  _selectedFileName = null;
                  _selectedFileSize = null;
                }),
              )
            : const _EmptyDropZone(),
      ),
    );
  }
}

class _EmptyDropZone extends StatelessWidget {
  const _EmptyDropZone({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.cloud_upload_outlined,
            size: 32,
            color: AppColors.accentCyan,
          ),
          SizedBox(height: AppSpacing.sm),
          Text(
            "Tap to browse files",
            style: AppTextStyles.body.copyWith(
              color: AppColors.textMuted,
            ),
          ),
          SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: 6,
            children: ["JPG", "PNG", "PDF", "MP3", "TXT"]
                .map((ext) => Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.backgroundPrimary,
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(color: AppColors.borderSubtle),
                  ),
                  child: Text(
                    ext,
                    style: AppTextStyles.micro,
                  ),
                ))
                .toList(),
          ),
        ],
      ),
    );
  }
}

class _SelectedFileDisplay extends StatelessWidget {
  final String name;
  final String size;
  final VoidCallback onRemove;

  const _SelectedFileDisplay({
    super.key,
    required this.name,
    required this.size,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.all(AppSpacing.lg),
      child: Row(
        children: [
          Icon(
            Icons.insert_drive_file_outlined,
            color: AppColors.accentCyan,
            size: 28,
          ),
          SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  name,
                  style: AppTextStyles.bodySmall.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  size,
                  style: AppTextStyles.micro,
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: onRemove,
            icon: Icon(
              Icons.close,
              size: 18,
              color: AppColors.textMuted,
            ),
          ),
        ],
      ),
    );
  }
}
