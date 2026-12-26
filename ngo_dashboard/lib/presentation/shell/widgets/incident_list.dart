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

  /// Shown instead of the list while there are no incidents at all.
  final Widget whenEmpty;
  const IncidentList({
    super.key,
    required this.incidents,
    required this.selectedId,
    required this.onTap,
    required this.whenEmpty,
  });

  @override
  State<IncidentList> createState() => _IncidentListState();
}

class _IncidentListState extends State<IncidentList> {
  IncidentStatus _filter = IncidentStatus.active;
  UNCluster? _need;
  bool _newestFirst = false;
  String _query = "";

  bool _matches(IncidentModel i) =>
      (_need == null || i.cluster == _need) &&
      (_query.isEmpty ||
          [
            i.location,
            i.description,
            i.reportedBy,
            i.cluster.label,
          ].any((s) => s.toLowerCase().contains(_query)));

  @override
  Widget build(BuildContext context) {
    if (widget.incidents.isEmpty) return widget.whenEmpty;
    final matching = widget.incidents.where(_matches).toList();
    int count(IncidentStatus s) => matching.where((i) => i.status == s).length;
    final shown = matching.where((i) => i.status == _filter).toList();
    // The server sends the most urgent first.
    if (_newestFirst) shown.sort((a, b) => b.reportedAt.compareTo(a.reportedAt));
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 8, 0),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
                  decoration: const InputDecoration(
                    isDense: true,
                    hintText: "Search incidents",
                    prefixIcon: Icon(Icons.search, size: 20, color: AppColors.textMuted),
                  ),
                ),
              ),
              PopupMenuButton<Object>(
                tooltip: "Filter and sort",
                icon: Badge(
                  isLabelVisible: _need != null || _newestFirst,
                  backgroundColor: AppColors.accent,
                  smallSize: 8,
                  child: const Icon(Icons.tune, color: AppColors.textSecondary),
                ),
                onSelected: (v) => setState(() {
                  if (v is bool) _newestFirst = v;
                  if (v is UNCluster) _need = v;
                  if (v == "all") _need = null;
                }),
                itemBuilder: (_) => [
                  CheckedPopupMenuItem(
                    value: false,
                    checked: !_newestFirst,
                    child: const Text("Most urgent first"),
                  ),
                  CheckedPopupMenuItem(
                    value: true,
                    checked: _newestFirst,
                    child: const Text("Newest first"),
                  ),
                  const PopupMenuDivider(),
                  CheckedPopupMenuItem(
                    value: "all",
                    checked: _need == null,
                    child: const Text("All needs"),
                  ),
                  for (final c in UNCluster.values)
                    CheckedPopupMenuItem(value: c, checked: _need == c, child: Text(c.label)),
                ],
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: Row(
            children: [
              for (final (s, label) in const [
                (IncidentStatus.active, "Open"),
                (IncidentStatus.deployed, "Deployed"),
                (IncidentStatus.resolved, "Resolved"),
              ]) ...[
                if (s != IncidentStatus.active) const SizedBox(width: 6),
                ChoiceChip(
                  label: Text("$label ${count(s)}"),
                  labelStyle: AppTextStyles.label.copyWith(
                    color: s == _filter ? AppColors.accent : AppColors.textSecondary,
                  ),
                  labelPadding: const EdgeInsets.symmetric(horizontal: 4),
                  selected: s == _filter,
                  onSelected: (_) => setState(() => _filter = s),
                ),
              ],
            ],
          ),
        ),
        const Divider(),
        Expanded(
          child: shown.isEmpty
              ? _query.isNotEmpty || _need != null
                    ? const EmptyState(
                        icon: Icons.search_off,
                        title: "Nothing found",
                        message: "Try another search or filter, or look under the other tabs.",
                      )
                    : const EmptyState(
                        icon: Icons.check_circle_outline,
                        title: "Nothing here",
                        message: "No incidents in this state.",
                      )
              : ListView.separated(
                  itemCount: shown.length,
                  separatorBuilder: (_, _) => const Divider(),
                  itemBuilder: (_, k) => _Row(
                    incident: shown[k],
                    selected: shown[k].reportId == widget.selectedId,
                    onTap: () => widget.onTap(shown[k].reportId!),
                  ),
                ),
        ),
      ],
    );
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
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              IncidentMeta(
                incident,
                trailing: Text(timeAgo(incident.reportedAt), style: AppTextStyles.micro),
              ),
              const SizedBox(height: 6),
              Text(incident.location, style: AppTextStyles.h3),
              const SizedBox(height: 2),
              Text(
                incident.description,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.bodySmall,
              ),
              if (!incident.hasLocation && incident.status != IncidentStatus.resolved) ...[
                const SizedBox(height: 8),
                const Tag(
                  "Location not confirmed",
                  color: AppColors.accentAmber,
                  icon: Icons.location_off_outlined,
                ),
              ],
              if (incident.outsideArea && incident.status != IncidentStatus.resolved) ...[
                const SizedBox(height: 8),
                const Tag(
                  "Outside your area",
                  color: AppColors.accentAmber,
                  icon: Icons.wrong_location_outlined,
                ),
              ],
              if (showOffers) ...[
                const SizedBox(height: 8),
                Tag(
                  offers == 1
                      ? "1 volunteer offered to help"
                      : "$offers volunteers offered to help",
                  color: AppColors.accentPurple,
                  icon: Icons.volunteer_activism_outlined,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
