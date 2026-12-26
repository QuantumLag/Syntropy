import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:syntropy/core/constants/app_spacing.dart';
import 'package:syntropy/core/models/incident_model.dart';
import 'package:syntropy/core/services/api_service.dart';
import 'package:syntropy/core/theme/app_colors.dart';
import 'package:syntropy/core/theme/app_text_styles.dart';
import 'widgets/upload_zone.dart';
import 'widgets/processing_pipeline.dart';

class UploadBottomSheet extends StatefulWidget {
  const UploadBottomSheet({super.key});

  @override
  State<UploadBottomSheet> createState() => _UploadBottomSheetState();
}

class _UploadBottomSheetState extends State<UploadBottomSheet> {
  PlatformFile? _selectedFile;
  bool _isProcessing = false;
  final _locationController = TextEditingController();
  final _reportedByController = TextEditingController();
  final _notesController = TextEditingController();
  String _selectedCluster = "Detect automatically";
  final List<String> _clusters = [
    "Detect automatically",
    "Health",
    "WASH",
    "Food Security",
    "Protection",
    "Shelter",
    "Logistics",
    "Education",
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

  Future<IncidentModel> _process() {
    final file = _selectedFile!;
    final notes = [
      if (!_selectedCluster.startsWith("Detect")) "Suspected cluster: $_selectedCluster",
      _notesController.text.trim(),
    ].where((s) => s.isNotEmpty).join('\n');
    return ApiService.processReport(
      bytes: file.bytes!,
      fileName: file.name,
      location: _locationController.text.trim(),
      reportedBy: _reportedByController.text.trim(),
      notes: notes,
    );
  }

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.85,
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
                  Text("New report", style: AppTextStyles.h1),
                  const SizedBox(height: 4),
                  Text(
                    "Add a photo, voice note, PDF or text file. It is read, sorted and scored for you.",
                    style: AppTextStyles.caption,
                  ),
                  SizedBox(height: AppSpacing.xl),

                  // Upload zone
                  IgnorePointer(
                    ignoring: _isProcessing,
                    child: UploadZone(
                      onFileSelected: (file) =>
                          setState(() => _selectedFile = file),
                    ),
                  ),

                  SizedBox(height: AppSpacing.xl),

                  if (!_isProcessing) ...[
                    // Form fields
                    _FormField(
                      controller: _locationController,
                      label: "Location",
                      hint: "Landmark, street or area",
                      icon: Icons.location_on_outlined,
                    ),
                    SizedBox(height: AppSpacing.md),

                    _FormField(
                      controller: _reportedByController,
                      label: "Reported by",
                      hint: "Name",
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
                        color: AppColors.backgroundSecondary,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.borderDim),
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
                        hintText: "Anything else the team should know",
                      ),
                    ),

                    SizedBox(height: AppSpacing.xl),

                    // Submit button
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: _selectedFile?.bytes == null ? null : _handleSubmit,
                        child: const Text("Add report"),
                      ),
                    ),

                  ] else ...[
                    // Processing pipeline
                    ProcessingPipeline<IncidentModel>(
                      task: _process,
                      onComplete: (incident) =>
                          Navigator.of(context).pop(incident),
                      onCancel: () => setState(() => _isProcessing = false),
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
