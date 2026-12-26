import 'package:flutter/material.dart';
import 'package:syntropy/core/models/incident_model.dart';
import 'package:syntropy/core/theme/app_colors.dart';
import 'package:syntropy/core/theme/app_text_styles.dart';
import 'package:syntropy/presentation/common/ui.dart';

class VolunteersScreen extends StatefulWidget {
  final List<VolunteerModel> volunteers;
  const VolunteersScreen({super.key, required this.volunteers});

  @override
  State<VolunteersScreen> createState() => _VolunteersScreenState();
}

class _VolunteersScreenState extends State<VolunteersScreen> {
  bool _availableOnly = false;
  String _query = "";

  (String, Color) _state(VolunteerModel v) {
    if (v.status == 'off_duty') return ("Off duty", AppColors.textMuted);
    if (!v.isAvailable) return ("At capacity", AppColors.accentAmber);
    if (v.activeDeployments > 0) {
      return ("${v.activeDeployments} active", AppColors.clusterWASH);
    }
    return ("Available", AppColors.accentGreen);
  }

  @override
  Widget build(BuildContext context) {
    final q = _query.toLowerCase();
    final shown = widget.volunteers
        .where((v) =>
            (!_availableOnly || v.isAvailable) &&
            [v.name, v.specialty, v.area].any((s) => (s ?? '').toLowerCase().contains(q)))
        .toList();
    final available = widget.volunteers.where((v) => v.isAvailable).length;
    return ListView(padding: const EdgeInsets.all(24), children: [
      Text("Volunteers", style: AppTextStyles.h1),
      const SizedBox(height: 4),
      Text("$available of ${widget.volunteers.length} can take a mission now",
          style: AppTextStyles.bodySmall),
      const SizedBox(height: 16),
      TextField(
        onChanged: (v) => setState(() => _query = v),
        decoration: const InputDecoration(
            hintText: "Search by name, skill or area",
            prefixIcon: Icon(Icons.search, color: AppColors.textMuted)),
      ),
      const SizedBox(height: 12),
      Align(
        alignment: Alignment.centerLeft,
        child: FilterChip(
            label: const Text("Available only"),
            selected: _availableOnly,
            onSelected: (v) => setState(() => _availableOnly = v)),
      ),
      const SizedBox(height: 16),
      if (shown.isEmpty)
        const EmptyState(
            icon: Icons.person_search_outlined,
            title: "No volunteers found",
            message: "Try a different search.")
      else
        Panel(
          padding: EdgeInsets.zero,
          child: Column(children: [
            for (final (k, v) in shown.indexed) ...[
              if (k > 0) const Divider(indent: 72),
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                leading: Avatar(v.initials),
                title: Text(v.name, style: AppTextStyles.title),
                subtitle: Text(
                    [?v.specialty, ?v.area, "${v.missionsCompleted} missions done"].join(" · "),
                    style: AppTextStyles.caption),
                trailing: Tag(_state(v).$1, color: _state(v).$2),
              ),
            ],
          ]),
        ),
    ]);
  }
}
