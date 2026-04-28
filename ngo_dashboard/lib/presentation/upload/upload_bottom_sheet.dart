import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/constants/app_spacing.dart';
import 'widgets/upload_zone.dart';
import 'widgets/processing_pipeline.dart';

class UploadBottomSheet extends StatefulWidget {
  const UploadBottomSheet({super.key});

  @override
  State<UploadBottomSheet> createState() => _UploadBottomSheetState();
}

class _UploadBottomSheetState extends State<UploadBottomSheet> {
  String? _selectedFileName;
  bool _isProcessing = false;
  final _locationController = TextEditingController();
  final _reportedByController = TextEditingController();
  final _notesController = TextEditingController();
  String _selectedCluster = "Health";
  final List<String> _clusters = [
    "Health",
    "WASH",
    "Food Security",
    "Protection",
    "Shelter",
    "Logistics"
  ];

  @override
  void dispose() {
    _locationController.dispose();
    _reportedByController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  void _handleSubmit() {
    setState(() => _isProcessing = true);
  }

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.65,
      minChildSize: 0.4,
      maxChildSize: 0.92,
      expand: false,
      builder: (_, scrollController) => Container(
        decoration: BoxDecoration(
          color: AppColors.backgroundSecondary,
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(20),
            topRight: Radius.circular(20),
          ),
          border: Border(
            top: BorderSide(color: AppColors.borderSubtle, width: 1),
          ),
        ),
        child: Column(
          children: [
            // Drag handle
            Center(
              child: Container(
                margin: const EdgeInsets.only(top: 12, bottom: 8),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.backgroundTertiary,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),

            // Scrollable content
            Expanded(
              child: ListView(
                controller: scrollController,
                padding: EdgeInsets.all(AppSpacing.lg),
                children: [
                  // Title
                  Text("New field report", style: AppTextStyles.h2),
                  const SizedBox(height: 4),
                  Text(
                    "Upload raw field data for AI processing",
                    style: AppTextStyles.caption,
                  ),
                  SizedBox(height: AppSpacing.xl),

                  // Upload zone
                  UploadZone(
                    onFileSelected: (name) =>
                        setState(() => _selectedFileName = name),
                  ),

                  SizedBox(height: AppSpacing.xl),

                  if (!_isProcessing) ...[
                    // Form fields
                    _FormField(
                      controller: _locationController,
                      label: "Location",
                      hint: "e.g. Sector 14, Downtown",
                      icon: Icons.location_on_outlined,
                    ),
                    SizedBox(height: AppSpacing.md),

                    _FormField(
                      controller: _reportedByController,
                      label: "Reported by",
                      hint: "Field worker name or ID",
                      icon: Icons.person_outline,
                    ),
                    SizedBox(height: AppSpacing.md),

                    // Cluster dropdown
                    Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: AppSpacing.md,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.backgroundTertiary,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: AppColors.borderSubtle),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: _selectedCluster,
                          dropdownColor: AppColors.backgroundSecondary,
                          style: AppTextStyles.body,
                          icon: Icon(
                            Icons.keyboard_arrow_down,
                            color: AppColors.textMuted,
                          ),
                          isExpanded: true,
                          items: _clusters
                              .map(
                                (c) => DropdownMenuItem(
                                  value: c,
                                  child: Text(
                                    c,
                                    style: AppTextStyles.body,
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: (v) =>
                              setState(() => _selectedCluster = v!),
                        ),
                      ),
                    ),
                    SizedBox(height: AppSpacing.md),

                    TextField(
                      controller: _notesController,
                      maxLines: 4,
                      style: AppTextStyles.body,
                      decoration: InputDecoration(
                        labelText: "Additional notes",
                        alignLabelWithHint: true,
                        hintText: "Any additional context...",
                      ),
                    ),

                    SizedBox(height: AppSpacing.xl),

                    // Submit button
                    ElevatedButton(
                      onPressed: _selectedFileName == null
                          ? null
                          : _handleSubmit,
                      child: Text(
                        "Process Report",
                        style: AppTextStyles.body.copyWith(
                          color: AppColors.backgroundPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),

                  ] else ...[
                    // Processing pipeline
                    ProcessingPipeline(
                      onComplete: () =>
                          Navigator.of(context).pop(),
                    ),
                  ],

                  SizedBox(height: AppSpacing.xxxl),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FormField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final String hint;
  final IconData icon;

  const _FormField({
    super.key,
    required this.controller,
    required this.label,
    required this.hint,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      style: AppTextStyles.body,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        prefixIcon: Icon(
          icon,
          size: 18,
          color: AppColors.textMuted,
        ),
      ),
    );
  }
}
