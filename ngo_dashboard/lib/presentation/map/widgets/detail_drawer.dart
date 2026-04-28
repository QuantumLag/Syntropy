import 'package:flutter/material.dart';
import 'package:syntropy/core/constants/app_spacing.dart';
import 'package:syntropy/core/models/incident_model.dart';
import 'package:syntropy/core/theme/app_colors.dart';
import 'package:syntropy/core/theme/app_text_styles.dart';
import 'package:syntropy/presentation/map/widgets/mira_gauge_painter.dart';
import 'package:syntropy/presentation/map/widgets/score_breakdown_bar.dart';
import 'package:syntropy/presentation/map/widgets/sphere_check_tile.dart';
import 'package:syntropy/presentation/map/widgets/volunteer_team_card.dart';

String _formatTimeAgo(DateTime time) {
  final difference = DateTime.now().difference(time);
  if (difference.inMinutes < 60) {
    return '${difference.inMinutes} min ago';
  } else if (difference.inHours < 24) {
    return '${difference.inHours} hr ago';
  } else {
    return '${difference.inDays} d ago';
  }
}

class DetailDrawer extends StatelessWidget {
  final IncidentModel incident;
  final List<VolunteerModel> volunteers;
  final VoidCallback onClose;
  final VoidCallback onDeploy;

  const DetailDrawer({
    super.key,
    required this.incident,
    required this.volunteers,
    required this.onClose,
    required this.onDeploy,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: AppSpacing.detailDrawerWidth,
      decoration: BoxDecoration(
        color: AppColors.backgroundSecondary,
        border: Border(
          left: BorderSide(color: AppColors.borderSubtle, width: 1),
        ),
      ),
      child: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: EdgeInsets.all(AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _DrawerHeader(incident: incident, onClose: onClose),
                  SizedBox(height: AppSpacing.lg),
                  _SectionContainer(
                    label: "MIRA ENGINE",
                    labelColor: AppColors.accentPurple,
                    labelIcon: Icons.auto_awesome,
                    child: Column(
                      children: [
                        MiraGauge(incident: incident),
                        SizedBox(height: AppSpacing.lg),
                        ScoreBreakdownBar(
                          label: "Severity (40%)",
                          value: incident.severityScore,
                          maxValue: 40,
                          color: AppColors.accentRed,
                        ),
                        SizedBox(height: AppSpacing.md),
                        ScoreBreakdownBar(
                          label: "Urgency (40%)",
                          value: incident.urgencyScore,
                          maxValue: 40,
                          color: AppColors.accentAmber,
                        ),
                        SizedBox(height: AppSpacing.md),
                        ScoreBreakdownBar(
                          label: "Vulnerability (20%)",
                          value: incident.vulnerabilityScore,
                          maxValue: 20,
                          color: AppColors.accentPurple,
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: AppSpacing.lg),
                  _SectionContainer(
                    label: "SPHERE STANDARDS",
                    labelColor: AppColors.accentGreen,
                    labelIcon: Icons.shield_outlined,
                    child: Column(
                      children: incident.sphereChecks
                          .map((c) => SphereCheckTile(check: c))
                          .toList(),
                    ),
                  ),
                  SizedBox(height: AppSpacing.lg),
                  _DrawerSectionLabel(
                    label: "AI REASONING & EVIDENCE",
                    icon: Icons.psychology_outlined,
                    color: AppColors.accentCyan,
                  ),
                  SizedBox(height: AppSpacing.sm),
                  Text(
                    incident.aiReasoning,
                    style:
                        AppTextStyles.bodySmall.copyWith(height: 1.6),
                  ),
                  SizedBox(height: AppSpacing.lg),
                  _SectionContainer(
                    label: "STRATEGIC BRIEFING",
                    labelColor: AppColors.accentAmber,
                    labelIcon: Icons.list_alt_outlined,
                    child: Column(
                      children: incident.strategicBriefing
                          .asMap()
                          .entries
                          .map((e) => _BriefingItem(
                                number: e.key + 1,
                                text: e.value,
                              ))
                          .toList(),
                    ),
                  ),
                  SizedBox(height: AppSpacing.lg),
                  _DrawerSectionLabel(
                    label: "RECOMMENDED TEAM",
                    icon: Icons.group_outlined,
                    color: AppColors.textSecondary,
                  ),
                  SizedBox(height: AppSpacing.sm),
                  ...volunteers
                      .take(3)
                      .toList()
                      .asMap()
                      .entries
                      .map((e) => VolunteerTeamCard(
                            volunteer: e.value.copyWith(isLead: e.key == 0),
                          )),
                  SizedBox(height: AppSpacing.xxxl),
                ],
              ),
            ),
          ),
          _DeployButton(onDeploy: onDeploy),
        ],
      ),
    );
  }
}

class _DrawerHeader extends StatelessWidget {
  final IncidentModel incident;
  final VoidCallback onClose;

  const _DrawerHeader({
    required this.incident,
    required this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  _ClusterPill(incident.cluster),
                  SizedBox(width: AppSpacing.sm),
                  Text(incident.id, style: AppTextStyles.scoreSM),
                ],
              ),
              SizedBox(height: AppSpacing.sm),
              Text(incident.location, style: AppTextStyles.h2),
              SizedBox(height: 4),
              Text(
                "${_formatTimeAgo(incident.reportedAt)} · reported by ${incident.reportedBy}",
                style: AppTextStyles.caption,
              ),
            ],
          ),
        ),
        IconButton(
          onPressed: onClose,
          icon: const Icon(Icons.close, color: AppColors.textMuted, size: 20),
        ),
      ],
    );
  }
}

class _ClusterPill extends StatelessWidget {
  final UNCluster cluster;

  const _ClusterPill(this.cluster);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: cluster.color.withAlpha(38),
        border: Border.all(color: cluster.color, width: 1),
        borderRadius: BorderRadius.circular(AppSpacing.chipRadius),
      ),
      child: Text(
        cluster.label,
        style: AppTextStyles.scoreSM.copyWith(color: cluster.color),
      ),
    );
  }
}

class _SectionContainer extends StatelessWidget {
  final String label;
  final Color labelColor;
  final IconData labelIcon;
  final Widget child;

  const _SectionContainer({
    required this.label,
    required this.labelColor,
    required this.labelIcon,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _DrawerSectionLabel(
          label: label,
          icon: labelIcon,
          color: labelColor,
        ),
        SizedBox(height: AppSpacing.sm),
        child,
      ],
    );
  }
}

class _DrawerSectionLabel extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;

  const _DrawerSectionLabel({
    required this.label,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 16, color: color),
        SizedBox(width: AppSpacing.sm),
        Text(
          label,
          style: AppTextStyles.label.copyWith(color: color),
        ),
      ],
    );
  }
}

class _BriefingItem extends StatelessWidget {
  final int number;
  final String text;

  const _BriefingItem({required this.number, required this.text});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              color: AppColors.accentAmber.withAlpha(38),
              shape: BoxShape.circle,
              border:
                  Border.all(color: AppColors.accentAmber, width: 1),
            ),
            child: Center(
              child: Text(
                number.toString(),
                style: AppTextStyles.scoreSM
                    .copyWith(color: AppColors.accentAmber),
              ),
            ),
          ),
          SizedBox(width: AppSpacing.md),
          Expanded(
            child: Text(
              text,
              style: AppTextStyles.bodySmall.copyWith(height: 1.5),
            ),
          ),
        ],
      ),
    );
  }
}

class _DeployButton extends StatelessWidget {
  final VoidCallback onDeploy;

  const _DeployButton({required this.onDeploy});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: EdgeInsets.all(AppSpacing.lg),
      child: ElevatedButton.icon(
        onPressed: onDeploy,
        icon: const Icon(Icons.rocket_launch_outlined,
            size: 18, color: AppColors.backgroundPrimary),
        label: Text(
          "DEPLOY TEAM",
          style: AppTextStyles.body.copyWith(
            color: AppColors.backgroundPrimary,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.8,
          ),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.accentGreen,
          minimumSize: const Size(double.infinity, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppSpacing.buttonRadius),
          ),
        ),
      ),
    );
  }
}
