import 'package:flutter/material.dart';
import 'package:syntropy/core/models/incident_model.dart';
import 'package:syntropy/core/theme/app_colors.dart';
import 'package:syntropy/core/theme/app_text_styles.dart';
import 'package:syntropy/presentation/common/ui.dart';

/// Incidents grouped by what the coordinator has to do about them.
class IncidentList extends StatefulWidget {
  final List<IncidentModel> incidents;
  final String? selectedId;
  final ValueChanged<String> onTap;
  const IncidentList(
      {super.key, required this.incidents, required this.selectedId, required this.onTap});

  @override
  State<IncidentList> createState() => _IncidentListState();
}

class _IncidentListState extends State<IncidentList> {
  IncidentStatus _filter = IncidentStatus.active;

  @override
  Widget build(BuildContext context) {
    int count(IncidentStatus s) => widget.incidents.where((i) => i.status == s).length;
    final shown = widget.incidents.where((i) => i.status == _filter).toList();
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
        child: Row(children: [
          for (final (s, label) in const [
            (IncidentStatus.active, "Open"),
            (IncidentStatus.deployed, "Deployed"),
            (IncidentStatus.resolved, "Resolved"),
          ]) ...[
            if (s != IncidentStatus.active) const SizedBox(width: 6),
            ChoiceChip(
              label: Text("$label ${count(s)}"),
              labelStyle: AppTextStyles.label
                  .copyWith(color: s == _filter ? AppColors.accent : AppColors.textSecondary),
              labelPadding: const EdgeInsets.symmetric(horizontal: 4),
              selected: s == _filter,
              onSelected: (_) => setState(() => _filter = s),
            ),
          ],
        ]),
      ),
      const Divider(),
      Expanded(
        child: shown.isEmpty
            ? const EmptyState(
                icon: Icons.check_circle_outline,
                title: "Nothing here",
                message: "No incidents in this state.")
            : ListView.separated(
                itemCount: shown.length,
                separatorBuilder: (_, _) => const Divider(),
                itemBuilder: (_, k) => _Row(
                    incident: shown[k],
                    selected: shown[k].reportId == widget.selectedId,
                    onTap: () => widget.onTap(shown[k].reportId!)),
              ),
      ),
    ]);
  }
}

class _Row extends StatelessWidget {
  final IncidentModel incident;
  final bool selected;
  final VoidCallback onTap;
  const _Row({required this.incident, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final offers = incident.missionUpdates.where((u) => u.status == 'offered').length;
    final showOffers = incident.status == IncidentStatus.active && offers > 0;
    return Material(
      color: selected ? AppColors.accentSoft : AppColors.backgroundSecondary,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 16, 14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            IncidentMeta(incident,
                trailing: Text(timeAgo(incident.reportedAt), style: AppTextStyles.micro)),
            const SizedBox(height: 6),
            Text(incident.location, style: AppTextStyles.h3),
            const SizedBox(height: 2),
            Text(incident.description,
                maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTextStyles.bodySmall),
            if (showOffers) ...[
              const SizedBox(height: 8),
              Tag(offers == 1 ? "1 volunteer offered to help" : "$offers volunteers offered to help",
                  color: AppColors.accentPurple, icon: Icons.volunteer_activism_outlined),
            ],
          ]),
        ),
      ),
    );
  }
}
