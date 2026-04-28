import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/constants/app_spacing.dart';

class VaultFilterChipRow extends StatefulWidget {
  final ValueChanged<String> onFilterChanged;

  const VaultFilterChipRow({
    super.key,
    required this.onFilterChanged,
  });

  @override
  State<VaultFilterChipRow> createState() => _VaultFilterChipRowState();
}

class _VaultFilterChipRowState extends State<VaultFilterChipRow> {
  String _selected = "All";
  final List<String> _filters = [
    "All",
    "Images",
    "Audio",
    "PDF",
    "Forms",
    "Processing"
  ];

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.md,
      ),
      child: Row(
        children: _filters.map((f) => _buildChip(f)).toList(),
      ),
    );
  }

  Widget _buildChip(String label) {
    return GestureDetector(
      onTap: () {
        setState(() => _selected = label);
        widget.onFilterChanged(label);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        margin: EdgeInsets.only(right: AppSpacing.sm),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: _selected == label
              ? AppColors.accentCyan.withAlpha(38)
              : AppColors.backgroundTertiary,
          borderRadius: BorderRadius.circular(AppSpacing.chipRadius),
          border: Border.all(
            color: _selected == label
                ? AppColors.accentCyan
                : AppColors.borderSubtle,
            width: 1,
          ),
        ),
        child: Text(
          label,
          style: AppTextStyles.bodySmall.copyWith(
            color: _selected == label
                ? AppColors.accentCyan
                : AppColors.textMuted,
            fontWeight:
                _selected == label ? FontWeight.w600 : FontWeight.w400,
          ),
        ),
      ),
    );
  }
}
