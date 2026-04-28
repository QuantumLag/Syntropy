import 'package:flutter/material.dart';
import 'package:syntropy/core/theme/app_colors.dart';
import 'package:syntropy/core/constants/app_spacing.dart';
import 'package:syntropy/core/theme/app_text_styles.dart';

class StatCard extends StatefulWidget {
  final String label;
  final String value;
  final String unit; // e.g. "min", "%" — empty string if none
  final Color accentColor;
  final IconData icon;
  final String trend; // e.g. "+12% this week" — empty if none

  const StatCard({
    super.key,
    required this.label,
    required this.value,
    required this.unit,
    required this.accentColor,
    required this.icon,
    required this.trend,
  });

  @override
  State<StatCard> createState() => _StatCardState();
}

class _StatCardState extends State<StatCard>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );
    _animation = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic),
    );
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _animation,
      builder: (_, _) {
        return Container(
          padding: EdgeInsets.all(AppSpacing.lg),
          decoration: BoxDecoration(
            color: AppColors.backgroundSecondary,
            borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
            border: Border.all(color: AppColors.borderSubtle, width: 1),
          ),
          child: Opacity(
            opacity: _animation.value,
            child: Transform.scale(
              scale: 0.95 + (_animation.value * 0.05),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Top row: label + icon
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          widget.label.toUpperCase(),
                          style: AppTextStyles.label,
                        ),
                      ),
                      Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: widget.accentColor.withAlpha(31),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Icon(
                          widget.icon,
                          size: 16,
                          color: widget.accentColor,
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: AppSpacing.md),
                  // Animated value
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        widget.value,
                        style: AppTextStyles.scoreXL.copyWith(
                          color: widget.accentColor,
                          fontSize: 28,
                        ),
                      ),
                      if (widget.unit.isNotEmpty) ...[
                        SizedBox(width: 4),
                        Padding(
                          padding: EdgeInsets.only(bottom: 4),
                          child: Text(
                            widget.unit,
                            style: AppTextStyles.bodySmall.copyWith(
                              color: AppColors.textMuted,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  if (widget.trend.isNotEmpty) ...[
                    SizedBox(height: AppSpacing.sm),
                    Row(
                      children: [
                        Icon(
                          Icons.trending_up_rounded,
                          size: 12,
                          color: AppColors.accentGreen,
                        ),
                        SizedBox(width: 4),
                        Text(
                          widget.trend,
                          style: AppTextStyles.micro.copyWith(
                            color: AppColors.accentGreen,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
