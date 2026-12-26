import 'dart:async';

import 'package:flutter/material.dart';
import 'package:syntropy/core/theme/app_colors.dart';
import 'package:syntropy/core/theme/app_text_styles.dart';
import 'package:syntropy/core/constants/app_spacing.dart';

/// Shows pipeline progress for a real backend task. Intermediate steps advance
/// on a timer (the backend doesn't stream progress), but "Done" is only reached
/// when [task] completes; errors are shown with a retry option.
class ProcessingPipeline<T> extends StatefulWidget {
  final Future<T> Function() task;
  final ValueChanged<T> onComplete;
  final VoidCallback onCancel;

  const ProcessingPipeline({
    super.key,
    required this.task,
    required this.onComplete,
    required this.onCancel,
  });

  @override
  State<ProcessingPipeline<T>> createState() => _ProcessingPipelineState<T>();
}

class _ProcessingPipelineState<T> extends State<ProcessingPipeline<T>> {
  int _currentStep = 0;
  String? _error;
  final List<Timer> _timers = [];
  final List<String> _steps = [
    "Uploading",
    "Reading the file",
    "Working out needs and priority",
    "Saving",
    "Done",
  ];

  @override
  void initState() {
    super.initState();
    _run();
  }

  @override
  void dispose() {
    for (final t in _timers) {
      t.cancel();
    }
    super.dispose();
  }

  void _run() {
    setState(() {
      _currentStep = 0;
      _error = null;
    });
    for (final t in _timers) {
      t.cancel();
    }
    _timers
      ..clear()
      ..add(Timer(const Duration(milliseconds: 700), () => _advanceTo(1)))
      ..add(Timer(const Duration(milliseconds: 3500), () => _advanceTo(2)));

    widget.task().then((result) {
      if (!mounted) return;
      for (final t in _timers) {
        t.cancel();
      }
      setState(() => _currentStep = 3);
      _timers.add(Timer(const Duration(milliseconds: 400), () {
        if (!mounted) return;
        setState(() => _currentStep = 4);
        _timers.add(Timer(const Duration(milliseconds: 500), () {
          if (mounted) widget.onComplete(result);
        }));
      }));
    }).catchError((Object e) {
      if (!mounted) return;
      for (final t in _timers) {
        t.cancel();
      }
      setState(() => _error = e.toString());
    });
  }

  void _advanceTo(int step) {
    if (mounted && _error == null && _currentStep < step) {
      setState(() => _currentStep = step);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ..._steps.asMap().entries.map((e) {
          final index = e.key;
          final label = e.value;
          final failed = _error != null && index == _currentStep;
          final isDone = index < _currentStep || (index == 4 && _currentStep == 4);
          final isActive = index == _currentStep && !isDone;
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
                    child: failed
                        ? const Icon(Icons.error_outline,
                            size: 20, color: AppColors.accentRed)
                        : isDone
                            ? const Icon(Icons.check_circle_rounded,
                                size: 20, color: AppColors.accentGreen)
                            : isActive
                                ? const SizedBox(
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
                  const SizedBox(width: AppSpacing.md),
                  Text(
                    label,
                    style: AppTextStyles.bodySmall.copyWith(
                      color: failed
                          ? AppColors.accentRed
                          : isDone
                              ? AppColors.accentGreen
                              : isActive
                                  ? AppColors.textPrimary
                                  : AppColors.textMuted,
                      fontWeight: isActive ? FontWeight.w600 : FontWeight.w400,
                    ),
                  ),
                ],
              ),
            ),
          );
        }),
        if (_error != null) ...[
          const SizedBox(height: AppSpacing.md),
          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: AppColors.accentRed.withAlpha(20),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: AppColors.accentRed.withAlpha(100)),
            ),
            child: Text(
              "Couldn't add the report. $_error",
              style: AppTextStyles.caption.copyWith(color: AppColors.accentRed),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              FilledButton(onPressed: _run, child: const Text("Try again")),
              const SizedBox(width: AppSpacing.md),
              TextButton(onPressed: widget.onCancel, child: const Text("Back")),
            ],
          ),
        ],
      ],
    );
  }
}
