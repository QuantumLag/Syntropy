import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/models/incident_model.dart';
import 'widgets/filter_chip_row.dart';
import 'widgets/file_grid_card.dart';

class VaultScreen extends StatefulWidget {
  final List<ReportFile> files;

  const VaultScreen({
    super.key,
    required this.files,
  });

  @override
  State<VaultScreen> createState() => _VaultScreenState();
}

class _VaultScreenState extends State<VaultScreen> {
  String _activeFilter = "All";

  List<ReportFile> get _filteredFiles {
    if (_activeFilter == "All") return widget.files;
    if (_activeFilter == "Processing") {
      return widget.files.where((f) => f.isProcessing).toList();
    }
    final type = _activeFilter.toLowerCase()
        .replaceAll("images", "image")
        .replaceAll("forms", "form");
    return widget.files.where((f) => f.fileType == type).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // Top bar
        Container(
          height: 64,
          padding: EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          color: AppColors.backgroundSecondary,
          child: Row(
            children: [
              Icon(
                Icons.folder_open_outlined,
                color: AppColors.accentCyan,
                size: 20,
              ),
              SizedBox(width: AppSpacing.sm),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text("NGO Vault", style: AppTextStyles.h3),
                  Text(
                    "${widget.files.length} files · last sync 2 min ago",
                    style: AppTextStyles.micro,
                  ),
                ],
              ),
              const Spacer(),
              _VaultIconButton(icon: Icons.search_outlined),
              SizedBox(width: AppSpacing.sm),
              _VaultIconButton(icon: Icons.grid_view_outlined),
            ],
          ),
        ),

        // Filter chip row
        VaultFilterChipRow(
          onFilterChanged: (f) => setState(() => _activeFilter = f),
        ),

        Divider(
          height: 1,
          color: AppColors.borderSubtle,
        ),

        // File grid
        Expanded(
          child: _filteredFiles.isEmpty
              ? const _EmptyState()
              : GridView.builder(
                  padding: EdgeInsets.all(AppSpacing.lg),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    crossAxisSpacing: AppSpacing.md,
                    mainAxisSpacing: AppSpacing.md,
                    childAspectRatio: 0.78,
                  ),
                  itemCount: _filteredFiles.length,
                  itemBuilder: (_, i) =>
                      FileGridCard(file: _filteredFiles[i]),
                ),
        ),
      ],
    );
  }
}

class _VaultIconButton extends StatelessWidget {
  final IconData icon;

  const _VaultIconButton({
    super.key,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        color: AppColors.backgroundTertiary,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Center(
        child: Icon(
          icon,
          size: 18,
          color: AppColors.textMuted,
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.folder_off_outlined,
            size: 40,
            color: AppColors.textMuted,
          ),
          SizedBox(height: AppSpacing.md),
          Text(
            "No files match this filter",
            style: AppTextStyles.body.copyWith(
              color: AppColors.textMuted,
            ),
          ),
        ],
      ),
    );
  }
}
