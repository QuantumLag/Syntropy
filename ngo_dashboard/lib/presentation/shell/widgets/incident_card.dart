import 'package:flutter/material.dart';
import 'package:syntropy/core/models/incident_model.dart';
import 'package:syntropy/core/theme/app_colors.dart';
import 'package:syntropy/core/constants/app_spacing.dart';
import 'package:syntropy/core/theme/app_text_styles.dart';
import 'package:syntropy/presentation/shell/widgets/p_badge_painter.dart';

class IncidentCard extends StatefulWidget {
  final IncidentModel incident;
  final bool isSelected;
  final VoidCallback onTap;

  const IncidentCard({
    super.key,
    required this.incident,
    required this.isSelected,
    required this.onTap,
  });

  @override
  State<IncidentCard> createState() => _IncidentCardState();
}

class _IncidentCardState extends State<IncidentCard> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: widget.onTap,
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 1.0, end: _pressed ? 0.97 : 1.0),
        duration: Duration(milliseconds: 100),
        builder: (_, scale, child) {
          return Transform.scale(scale: scale, child: child);
        },
        child: Container(
          margin: const EdgeInsets.only(bottom: AppSpacing.md),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 100),
              decoration: BoxDecoration(
                color: widget.isSelected
                    ? AppColors.backgroundTertiary
                    : AppColors.backgroundSecondary,
                border: Border(
                  left: BorderSide(
                    color: widget.incident.cluster.color,
                    width: 3,
                  ),
                  top: BorderSide(
                      color: widget.isSelected
                          ? AppColors.accentCyan.withAlpha(77)
                          : AppColors.borderSubtle,
                      width: 1),
                  right: BorderSide(
                      color: widget.isSelected
                          ? AppColors.accentCyan.withAlpha(77)
                          : AppColors.borderSubtle,
                      width: 1),
                  bottom: BorderSide(
                      color: widget.isSelected
                          ? AppColors.accentCyan.withAlpha(77)
                          : AppColors.borderSubtle,
                      width: 1),
                ),
                boxShadow: widget.isSelected
                    ? [
                        BoxShadow(
                          color: AppColors.accentCyan.withAlpha(20),
                          blurRadius: 12,
                          spreadRadius: 0,
                        )
                      ]
                    : [],
              ),
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _CardTopRow(incident: widget.incident),
                    const SizedBox(height: AppSpacing.sm),
                    _CardLocation(incident: widget.incident),
                    const SizedBox(height: AppSpacing.xs),
                    _CardDescription(incident: widget.incident),
                    const SizedBox(height: AppSpacing.md),
                    const Divider(color: AppColors.borderSubtle, height: 1),
                    const SizedBox(height: AppSpacing.md),
                    _CardFooter(incident: widget.incident),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CardTopRow extends StatelessWidget {
  final IncidentModel incident;
  const _CardTopRow({required this.incident});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: incident.cluster.color.withAlpha(38),
            border: Border.all(color: incident.cluster.color, width: 1),
            borderRadius: BorderRadius.circular(AppSpacing.chipRadius),
          ),
          child: Text(
            incident.cluster.label,
            style: AppTextStyles.scoreSM.copyWith(
              color: incident.cluster.color,
            ),
          ),
        ),
        const Spacer(),
        PBadgeWidget(priority: incident.priority),
      ],
    );
  }
}

class _CardLocation extends StatelessWidget {
  final IncidentModel incident;
  const _CardLocation({required this.incident});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(Icons.location_on, size: 12, color: incident.cluster.color),
        const SizedBox(width: 4),
        Text(incident.location,
            style: AppTextStyles.body
                .copyWith(fontWeight: FontWeight.w600)),
      ],
    );
  }
}

class _CardDescription extends StatelessWidget {
  final IncidentModel incident;
  const _CardDescription({required this.incident});

  @override
  Widget build(BuildContext context) {
    return Text(
      incident.description,
      style: AppTextStyles.bodySmall,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
    );
  }
}

class _CardFooter extends StatelessWidget {
  final IncidentModel incident;
  const _CardFooter({required this.incident});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _TimeChip(reportedAt: incident.reportedAt),
        const SizedBox(width: AppSpacing.sm),
        _StatusChip(status: incident.status),
      ],
    );
  }
}

String _formatTimeAgo(DateTime time) {
  final difference = DateTime.now().difference(time);
  if (difference.inMinutes < 60) {
    return '${difference.inMinutes} min ago';
  } else {
    return '${difference.inHours} hr ago';
  }
}

class _TimeChip extends StatelessWidget {
  final DateTime reportedAt;
  const _TimeChip({required this.reportedAt});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.backgroundTertiary,
        border: Border.all(color: AppColors.borderSubtle),
        borderRadius: BorderRadius.circular(AppSpacing.chipRadius),
      ),
      child: Row(
        children: [
          const Icon(Icons.access_time, size: 10, color: AppColors.textMuted),
          const SizedBox(width: 4),
          Text(_formatTimeAgo(reportedAt), style: AppTextStyles.micro),
        ],
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  final IncidentStatus status;
  const _StatusChip({required this.status});

  @override
  Widget build(BuildContext context) {
    if (status == IncidentStatus.processing) {
      return _PulsingStatusChip(status: status);
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: status.color.withAlpha(38),
        border: Border.all(color: status.color),
        borderRadius: BorderRadius.circular(AppSpacing.chipRadius),
      ),
      child: Text(
        status.label,
        style: AppTextStyles.scoreSM.copyWith(color: status.color),
      ),
    );
  }
}

class _PulsingStatusChip extends StatefulWidget {
  final IncidentStatus status;
  const _PulsingStatusChip({required this.status});

  @override
  State<_PulsingStatusChip> createState() => _PulsingStatusChipState();
}

class _PulsingStatusChipState extends State<_PulsingStatusChip>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    )..repeat(reverse: true);
    _animation = Tween<double>(begin: 0.4, end: 1.0).animate(_controller);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _animation,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: widget.status.color.withAlpha(38),
          border: Border.all(color: widget.status.color),
          borderRadius: BorderRadius.circular(AppSpacing.chipRadius),
        ),
        child: Text(
          widget.status.label,
          style: AppTextStyles.scoreSM.copyWith(color: widget.status.color),
        ),
      ),
    );
  }
}
