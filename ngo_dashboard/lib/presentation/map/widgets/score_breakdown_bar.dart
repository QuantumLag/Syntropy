import 'package:flutter/material.dart';
import 'package:syntropy/core/theme/app_colors.dart';
import 'package:syntropy/core/theme/app_text_styles.dart';

class ScoreBreakdownBar extends StatefulWidget {
  final String label;
  final double value;
  final double maxValue;
  final Color color;

  const ScoreBreakdownBar({
    super.key,
    required this.label,
    required this.value,
    required this.maxValue,
    required this.color,
  });

  @override
  State<ScoreBreakdownBar> createState() => _ScoreBreakdownBarState();
}

class _ScoreBreakdownBarState extends State<ScoreBreakdownBar>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    final curved = CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic);
    _animation = Tween<double>(begin: 0, end: widget.value).animate(curved);
    Future.delayed(const Duration(milliseconds: 300), () {
      if (mounted) {
        _controller.forward();
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(widget.label, style: AppTextStyles.caption),
            const Spacer(),
            Text(
              "${widget.value.toStringAsFixed(1)} / ${widget.maxValue.toStringAsFixed(0)}",
              style: AppTextStyles.scoreSM,
            ),
          ],
        ),
        const SizedBox(height: 6),
        Container(
          height: 4,
          decoration: BoxDecoration(
            color: AppColors.backgroundTertiary,
            borderRadius: BorderRadius.circular(2),
          ),
          child: AnimatedBuilder(
            animation: _animation,
            builder: (_, _) => FractionallySizedBox(
              widthFactor: _animation.value / widget.maxValue,
              child: Container(
                decoration: BoxDecoration(
                  color: widget.color,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
