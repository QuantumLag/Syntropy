import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/constants/app_spacing.dart';

class ProcessingPipeline extends StatefulWidget {
  final VoidCallback onComplete;

  const ProcessingPipeline({
    super.key,
    required this.onComplete,
  });

  @override
  State<ProcessingPipeline> createState() => _ProcessingPipelineState();
}

class _ProcessingPipelineState extends State<ProcessingPipeline> {
  int _currentStep = 0;
  final List<String> _steps = [
    "Uploading...",
    "AI processing...",
    "Extracting fields...",
    "Storing to vault...",
    "Done",
  ];
  bool _complete = false;

  @override
  void initState() {
    super.initState();
    _startPipeline();
  }

  void _startPipeline() {
    Future.delayed(const Duration(milliseconds: 800), () {
      if (mounted) setState(() => _currentStep = 1);
    });

    Future.delayed(const Duration(milliseconds: 1800), () {
      if (mounted) setState(() => _currentStep = 2);
    });

    Future.delayed(const Duration(milliseconds: 2800), () {
      if (mounted) setState(() => _currentStep = 3);
    });

    Future.delayed(const Duration(milliseconds: 3600), () {
      if (mounted) {
        setState(() {
          _currentStep = 4;
          _complete = true;
        });
        Future.delayed(const Duration(milliseconds: 600), () {
          widget.onComplete();
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: _steps.asMap().entries.map((e) {
        final index = e.key;
        final label = e.value;
        final isDone = index < _currentStep;
        final isActive = index == _currentStep;
        final isPending = index > _currentStep;

        return AnimatedOpacity(
          duration: const Duration(milliseconds: 300),
          opacity: isPending ? 0.35 : 1.0,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              children: [
                SizedBox(
                  width: 20,
                  height: 20,
                  child: isDone
                      ? Icon(
                          Icons.check_circle_rounded,
                          size: 20,
                          color: AppColors.accentGreen,
                        )
                      : isActive
                          ? SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: AppColors.accentCyan,
                              ),
                            )
                          : Container(
                              width: 16,
                              height: 16,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: AppColors.borderSubtle,
                                  width: 1.5,
                                ),
                              ),
                            ),
                ),
                SizedBox(width: AppSpacing.md),
                Text(
                  label,
                  style: AppTextStyles.bodySmall.copyWith(
                    color: isDone
                        ? AppColors.accentGreen
                        : isActive
                            ? AppColors.textPrimary
                            : AppColors.textMuted,
                    fontWeight:
                        isActive ? FontWeight.w600 : FontWeight.w400,
                  ),
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }
}
