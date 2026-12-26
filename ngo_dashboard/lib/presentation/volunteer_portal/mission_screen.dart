import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:syntropy/core/models/incident_model.dart';
import 'package:syntropy/core/services/api_service.dart';
import 'package:syntropy/core/theme/app_colors.dart';
import 'package:syntropy/core/theme/app_text_styles.dart';
import 'package:syntropy/presentation/common/ui.dart';
import 'package:syntropy/presentation/volunteer_portal/volunteer_controller.dart';
import 'package:syntropy/presentation/volunteer_portal/volunteer_portal.dart';
import 'package:url_launcher/url_launcher.dart';

class MissionProgress extends StatelessWidget {
  final int step; // 0 assigned, 1 en route, 2 on site, 3 done
  const MissionProgress({super.key, required this.step});

  static const labels = ["Assigned", "En route", "On site", "Done"];

  @override
  Widget build(BuildContext context) => Semantics(
        label: "Progress: ${labels[step]}",
        child: ExcludeSemantics(
          child: Row(children: [
            for (final (i, label) in labels.indexed) ...[
              if (i > 0) const SizedBox(width: 4),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Container(
                      height: 5,
                      decoration: BoxDecoration(
                          color: i <= step ? AppColors.accent : AppColors.borderSubtle,
                          borderRadius: BorderRadius.circular(3))),
                  const SizedBox(height: 6),
                  Text(label,
                      style: AppTextStyles.micro.copyWith(
                          color: i == step ? AppColors.accent : null,
                          fontWeight: i == step ? FontWeight.w500 : null)),
                ]),
              ),
            ],
          ]),
        ),
      );
}

class MissionScreen extends StatelessWidget {
  final VolunteerController controller;
  final String reportId;
  const MissionScreen({super.key, required this.controller, required this.reportId});

  Future<void> _directions(IncidentModel i) async {
    // Without a confirmed position, let the maps app search for the place name.
    final at = Uri.encodeComponent(i.hasLocation ? "${i.latitude},${i.longitude}" : i.location);
    final maps = Uri.parse("https://www.google.com/maps/dir/?api=1&destination=$at");
    // geo: opens whichever maps app is installed, which can navigate offline.
    if (!kIsWeb && await launchUrl(Uri.parse("geo:${i.hasLocation ? at : "0,0"}?q=$at"))) return;
    await launchUrl(maps, mode: LaunchMode.externalApplication);
  }

  Future<void> _advance(BuildContext context, VolunteerMission m) async {
    const next = ['en_route', 'on_site', 'completed'];
    final status = next[m.step];
    String? note;
    if (status == 'completed') {
      note = await askNote(context,
          title: "Finish your part",
          message: "This closes the mission for you.",
          hint: "What was done? For example: 40 families received clean water",
          action: "Mark as done");
      if (note == null) return;
    }
    await controller.postUpdate(reportId, status, note: note);
  }

  Future<void> _note(BuildContext context) async {
    final note = await askNote(context,
        title: "Update your coordinator",
        hint: "For example: road is blocked at the north gate, need two more stretchers",
        action: "Send update",
        required: true);
    if (note != null) await controller.postUpdate(reportId, 'note', note: note);
  }

  @override
  Widget build(BuildContext context) {
    return PhonePage(
      child: ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          final m = controller.mission(reportId);
          if (m == null) {
            return Scaffold(
                appBar: AppBar(),
                body: const EmptyState(
                    icon: Icons.assignment_late_outlined,
                    title: "This mission is no longer assigned to you",
                    message: "Your coordinator may have changed the team."));
          }
          final i = m.incident;
          final brief = controller.data?.briefings[reportId];
          final waiting = controller.waitingIds;
          Widget section(String title, List<Widget> children) => Padding(
                padding: const EdgeInsets.only(top: 24),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [SectionTitle(title), ...children]),
              );

          return Scaffold(
            backgroundColor: AppColors.backgroundSecondary,
            appBar: AppBar(title: const Text("Mission")),
            body: Column(children: [
              SyncBar(controller: controller),
              Expanded(
                child: ListView(padding: const EdgeInsets.all(20), children: [
                  IncidentMeta(i,
                      trailing: m.role == "Lead"
                          ? const Tag("Team lead", color: AppColors.accent)
                          : const Tag("Support")),
                  const SizedBox(height: 10),
                  Text(i.location, style: AppTextStyles.h1),
                  const SizedBox(height: 4),
                  Text(
                      [
                        if (m.distanceKm != null) "${m.distanceKm!.toStringAsFixed(1)} km away",
                        "reported ${timeAgo(i.reportedAt)}",
                      ].join(" · "),
                      style: AppTextStyles.caption),
                  const SizedBox(height: 20),
                  MissionProgress(step: m.step),
                  const SizedBox(height: 20),
                  OutlinedButton.icon(
                      onPressed: () => _directions(i),
                      icon: const Icon(Icons.directions_outlined, size: 20),
                      label: const Text("Get directions")),
                  if (i.gapAnalysis != null)
                    section("What's needed", [Text(i.gapAnalysis!, style: AppTextStyles.body)]),
                  section("Situation", [Text(i.description, style: AppTextStyles.body)]),
                  if (brief != null && brief.actions.isNotEmpty)
                    section("What to do", [
                      for (final (n, a) in brief.actions.indexed)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            SizedBox(
                                width: 24,
                                child: Text("${n + 1}.",
                                    style: AppTextStyles.body
                                        .copyWith(color: AppColors.textMuted))),
                            Expanded(child: Text(a, style: AppTextStyles.body)),
                          ]),
                        ),
                    ]),
                  if (brief != null && brief.team.isNotEmpty)
                    section("Your team", [
                      for (final v in brief.team)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: Avatar(v.initials),
                          title: Text(v.id == controller.id ? "${v.name} (you)" : v.name,
                              style: AppTextStyles.title),
                          subtitle: Text(
                              [if (v.isLead) "Team lead", if (v.specialty != null) v.specialty!]
                                  .join(" · "),
                              style: AppTextStyles.caption),
                          trailing: v.phone == null || v.id == controller.id
                              ? null
                              : IconButton(
                                  tooltip: "Call ${v.name}",
                                  onPressed: () => launchUrl(
                                      Uri(scheme: 'tel', path: v.phone!.replaceAll(' ', ''))),
                                  icon: const Icon(Icons.phone_outlined, color: AppColors.accent)),
                        ),
                    ]),
                  if (i.missionUpdates.isNotEmpty)
                    section("Updates", [
                      for (final u in i.missionUpdates.reversed)
                        UpdateRow(u, waiting: waiting.contains(u.clientId)),
                    ]),
                ]),
              ),
            ]),
            bottomNavigationBar: !m.isActive
                ? null
                : DecoratedBox(
                    decoration: const BoxDecoration(
                        color: AppColors.backgroundSecondary,
                        border: Border(top: BorderSide(color: AppColors.borderSubtle))),
                    child: SafeArea(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Row(children: [
                          OutlinedButton(
                              onPressed: () => _note(context), child: const Text("Add update")),
                          const SizedBox(width: 10),
                          Expanded(
                              child: FilledButton(
                                  onPressed: () => _advance(context, m),
                                  child: Text(const [
                                    "I'm on my way",
                                    "I've arrived",
                                    "Finish my part"
                                  ][m.step]))),
                        ]),
                      ),
                    ),
                  ),
          );
        },
      ),
    );
  }
}
