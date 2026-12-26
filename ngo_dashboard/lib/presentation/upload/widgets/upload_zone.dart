import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:syntropy/core/theme/app_colors.dart';
import 'package:syntropy/core/theme/app_text_styles.dart';
import 'package:syntropy/core/constants/app_spacing.dart';

class UploadZone extends StatefulWidget {
  /// Called with the picked file (bytes loaded), or null when it is removed.
  final ValueChanged<PlatformFile?> onFileSelected;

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
    final result = await FilePicker.platform.pickFiles(
      withData: true,
      type: FileType.custom,
      allowedExtensions: const [
        'jpg', 'jpeg', 'png', 'webp', 'gif', 'bmp',
        'mp3', 'wav', 'ogg', 'flac', 'm4a', 'aac',
        'pdf', 'txt', 'md', 'csv',
      ],
    );
    if (result != null && result.files.isNotEmpty) {
      final file = result.files.single;
      setState(() {
        _selectedFileName = file.name;
        final bytes = file.size;
        _selectedFileSize = bytes > 1024 * 1024
            ? "${(bytes / 1024 / 1024).toStringAsFixed(1)} MB"
            : "${(bytes / 1024).toStringAsFixed(0)} KB";
      });
      widget.onFileSelected(file);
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
                onRemove: () {
                  setState(() {
                    _selectedFileName = null;
                    _selectedFileSize = null;
                  });
                  widget.onFileSelected(null);
                },
              )
            : const _EmptyDropZone(),
      ),
    );
  }
}

class _EmptyDropZone extends StatelessWidget {
  const _EmptyDropZone();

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
            "Choose a file",
            style: AppTextStyles.title,
          ),
          const SizedBox(height: 2),
          Text("Photo, audio, PDF or text, up to 20 MB", style: AppTextStyles.caption),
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
