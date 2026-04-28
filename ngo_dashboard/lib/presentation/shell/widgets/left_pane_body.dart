import 'package:flutter/material.dart';
import 'package:syntropy/core/models/incident_model.dart';
import 'package:syntropy/core/theme/app_colors.dart';
import 'package:syntropy/core/constants/app_spacing.dart';
import 'package:syntropy/core/theme/app_text_styles.dart';
import 'package:syntropy/presentation/shell/widgets/incident_card.dart';
import 'package:syntropy/presentation/shell/widgets/report_file_row.dart';
import 'package:syntropy/presentation/upload/upload_bottom_sheet.dart';

class LeftPaneBody extends StatelessWidget {
  final List<IncidentModel> incidents;
  final List<ReportFile> files;
  final int? selectedIndex;
  final ValueChanged<int> onIncidentTap;

  const LeftPaneBody({
    super.key,
    required this.incidents,
    required this.files,
    this.selectedIndex,
    required this.onIncidentTap,
  });

  @override
  Widget build(BuildContext context) {
    final activeCount = incidents
        .where((i) => i.status == IncidentStatus.active)
        .length;
    return Column(
      children: [
        Expanded(
          child: incidents.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.inbox_outlined,
                        size: 36,
                        color: AppColors.textMuted,
                      ),
                      SizedBox(height: AppSpacing.md),
                      Text(
                        "No active incidents",
                        style: AppTextStyles.body.copyWith(
                          color: AppColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.lg, vertical: AppSpacing.lg),
                  children: [
                    _SectionLabel(
                      title: "INCIDENTS",
                      trailing: _ActiveCountBadge(count: activeCount),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    ...incidents.asMap().entries.map((e) => IncidentCard(
                          incident: e.value,
                          isSelected: selectedIndex == e.key,
                          onTap: () => onIncidentTap(e.key),
                        )),
                    const SizedBox(height: AppSpacing.xl),
                    _SectionLabel(
                      title: "ALL REPORTS",
                      trailing: GestureDetector(
                        onTap: () {},
                        child: Text("View All",
                            style: AppTextStyles.bodySmall
                                .copyWith(color: AppColors.accentCyan)),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    ...files.map((f) => ReportFileRow(file: f)),
                    const SizedBox(height: AppSpacing.xxxl),
                  ],
                ),
        ),
        const _NewUploadButton(),
      ],
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final String title;
  final Widget trailing;
  const _SectionLabel({required this.title, required this.trailing});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(title, style: AppTextStyles.label),
        const Spacer(),
        trailing,
      ],
    );
  }
}

class _ActiveCountBadge extends StatelessWidget {
  final int count;
  const _ActiveCountBadge({required this.count});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.accentCyan.withAlpha(38),
        border: Border.all(color: AppColors.accentCyan),
        borderRadius: BorderRadius.circular(AppSpacing.chipRadius),
      ),
      child: Text(
        count.toString(),
        style: AppTextStyles.scoreSM.copyWith(color: AppColors.accentCyan),
      ),
    );
  }
}

class _NewUploadButton extends StatelessWidget {
  const _NewUploadButton();

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.all(AppSpacing.lg),
      child: ElevatedButton.icon(
        onPressed: () {
          showModalBottomSheet(
            context: context,
            isScrollControlled: true,
            backgroundColor: Colors.transparent,
            builder: (_) => const UploadBottomSheet(),
          );
        },
        icon: const Icon(Icons.cloud_upload_outlined,
            size: 18, color: AppColors.backgroundPrimary),
        label: Text("NEW UPLOAD",
            style: AppTextStyles.body.copyWith(
                color: AppColors.backgroundPrimary,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.8)),
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.accentCyan,
          minimumSize: const Size(double.infinity, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppSpacing.buttonRadius),
          ),
        ),
      ),
    );
  }
}
