import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:syntropy/core/models/incident_model.dart';
import 'package:syntropy/core/services/api_service.dart';
import 'package:syntropy/core/theme/app_colors.dart';
import 'package:syntropy/core/theme/app_text_styles.dart';
import 'package:syntropy/presentation/common/report_photo.dart';
import 'package:syntropy/presentation/common/ui.dart';
import 'package:syntropy/presentation/map/location_picker.dart';
import 'package:syntropy/presentation/map/widgets/edit_incident.dart';

/// Everything about one incident, ending in the one action it needs next.
class DetailDrawer extends StatefulWidget {
  final IncidentModel incident;
  final VoidCallback onClose;
  final Future<void> Function(List<VolunteerModel> team) onDeploy;
  final Future<void> Function(String status) onStatusChange;
  final Future<void> Function() onChanged;
  final VoidCallback onDelete;

  const DetailDrawer({
    super.key,
    required this.incident,
    required this.onClose,
    required this.onDeploy,
    required this.onStatusChange,
    required this.onChanged,
    required this.onDelete,
  });

  @override
  State<DetailDrawer> createState() => _DetailDrawerState();
}

class _DetailDrawerState extends State<DetailDrawer> {
  BriefingResult? _brief;
  bool _loading = false;
  String? _error;
  bool _busy = false;

  IncidentModel get i => widget.incident;
  List<VolunteerModel> get _team => _brief?.team ?? const [];

  @override
  void initState() {
    super.initState();
    _fetch();
  }

  Future<void> _fetch({bool refresh = false}) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final b = await ApiService.fetchBriefing(i.reportId!, refresh: refresh);
      if (mounted) setState(() => _brief = b);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _pickSpot() async {
    final p = await pickLocation(context,
        title: "Where is this?",
        start: i.hasLocation ? LatLng(i.latitude!, i.longitude!) : null);
    if (p != null) {
      await _change(
          () => ApiService.setLocation(i.reportId!, latitude: p.latitude, longitude: p.longitude));
    }
  }

  Future<void> _findPlace() async {
    final c = TextEditingController(
        text: i.location == 'Location not given' ? '' : i.location);
    final place = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Find by name"),
        content: SizedBox(
          width: 380,
          child: TextField(
              controller: c,
              autofocus: true,
              onSubmitted: (t) => Navigator.pop(ctx, t),
              decoration: const InputDecoration(
                  labelText: "Place", hintText: "Village or area, town, state")),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("Cancel")),
          FilledButton(onPressed: () => Navigator.pop(ctx, c.text), child: const Text("Find")),
        ],
      ),
    );
    if (place != null && place.trim().isNotEmpty) {
      await _change(() => ApiService.setLocation(i.reportId!, place: place));
    }
  }

  Future<void> _change(Future<void> Function() save) async {
    try {
      await save();
      await widget.onChanged();
      if (mounted) await _fetch(); // the team and plan depend on what changed
    } catch (e) {
      if (mounted) showToast(context, "$e", error: true);
    }
  }

  Future<void> _edit() async {
    final changes = await editIncident(context, i);
    if (changes != null && changes.isNotEmpty) {
      await _change(() => ApiService.editIncident(i.reportId!, changes));
    }
  }

  Future<void> _analyse() async {
    setState(() => _busy = true);
    await _change(() => ApiService.analyseAgain(i.reportId!));
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _delete() async {
    final ok = await confirm(context,
        title: "Delete this incident?",
        message:
            "The report, its photo or recording, and all updates are deleted for good.${i.status == IncidentStatus.deployed ? " The team is released." : ""} If it was real and is finished, mark it as resolved instead.",
        action: "Delete",
        danger: true);
    if (ok) widget.onDelete();
  }

  Widget _location() {
    final (icon, text) = switch (i.locationSource) {
      _ when !i.hasLocation && i.locationPending => (
          Icons.location_searching,
          "Location not confirmed yet. It will be looked up when there's a connection."
        ),
      _ when !i.hasLocation => (
          Icons.location_off_outlined,
          "Location not confirmed. The team can't be matched by distance until you set it."
        ),
      'gps' => (Icons.my_location, "GPS position from the phone"),
      'map' => (Icons.location_on_outlined, "Marked on the map by a coordinator"),
      'document' => (Icons.location_on_outlined, "Coordinates written in the report"),
      'place_name' => (
          Icons.location_on_outlined,
          "Approximate, found by name: ${i.locationMatch ?? i.location}. Check it's the right place."
        ),
      _ => (Icons.location_on_outlined, "On the map"),
    };
    final color = i.hasLocation ? AppColors.textMuted : AppColors.accentAmber;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(width: 8),
        Expanded(child: Text(text, style: AppTextStyles.bodySmall)),
      ]),
      Wrap(children: [
        TextButton(onPressed: _findPlace, child: const Text("Find by name")),
        TextButton(onPressed: _pickSpot, child: const Text("Pick on map")),
      ]),
    ]);
  }

  Future<void> _act() async {
    setState(() => _busy = true);
    await switch (i.status) {
      IncidentStatus.deployed => widget.onStatusChange('resolved'),
      IncidentStatus.resolved => widget.onStatusChange('pending_review'),
      _ => widget.onDeploy(_team),
    };
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final open = i.status == IncidentStatus.active;
    final action = switch (i.status) {
      IncidentStatus.deployed => "Mark as resolved",
      IncidentStatus.resolved => "Reopen incident",
      _ => _team.isEmpty ? "Send team" : "Send this team of ${_team.length}",
    };
    Widget section(String title, List<Widget> children, {Widget? trailing}) => Padding(
          padding: const EdgeInsets.only(top: 24),
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [SectionTitle(title, trailing: trailing), ...children]),
        );

    return Material(
      color: AppColors.backgroundSecondary,
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 8, 0),
          child: Row(children: [
            Expanded(child: IncidentMeta(i)),
            PopupMenuButton<VoidCallback>(
              tooltip: "More",
              onSelected: (f) => f(),
              itemBuilder: (_) => [
                PopupMenuItem(value: _edit, child: const Text("Edit")),
                if (i.sourceFile != null)
                  PopupMenuItem(value: _analyse, enabled: !_busy, child: const Text("Analyse again")),
                PopupMenuItem(value: _delete, child: const Text("Delete")),
              ],
            ),
            IconButton(tooltip: "Close", onPressed: widget.onClose, icon: const Icon(Icons.close)),
          ]),
        ),
        Expanded(
          child: ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 24), children: [
            Text(i.location, style: AppTextStyles.h1),
            const SizedBox(height: 4),
            Text("Reported ${timeAgo(i.reportedAt)} by ${i.reportedBy}",
                style: AppTextStyles.caption),
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 6, children: [
              Tag(i.status.label, color: i.status.color),
              if (i.outsideArea)
                const Tag("Outside your area",
                    color: AppColors.accentAmber, icon: Icons.wrong_location_outlined),
            ]),
            if (i.photoUrl != null) ...[
              const SizedBox(height: 14),
              ReportPhoto(i.photoUrl!),
            ],
            const SizedBox(height: 14),
            _location(),
            if (i.gapAnalysis != null)
              section("What's needed", [
                Text(i.gapAnalysis!, style: AppTextStyles.body),
                for (final c in i.sphereChecks)
                  Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text("Below standard: ${c.standard}", style: AppTextStyles.caption)),
              ]),
            section("Situation", [
              Text(i.description, style: AppTextStyles.body),
              if (i.sourceFile != null)
                Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text("From ${i.sourceFile}", style: AppTextStyles.caption)),
            ]),
            if (i.missionUpdates.isNotEmpty)
              section("Field updates", [for (final u in i.missionUpdates.reversed) UpdateRow(u)]),
            section(open ? "Suggested team" : "Team", [
              if (_loading && _brief == null)
                Text("Finding volunteers with the right skills…",
                    style: AppTextStyles.bodySmall)
              else if (_error != null && _brief == null)
                Text("$_error", style: AppTextStyles.bodySmall)
              else if (_team.isEmpty)
                Text("No suitable volunteers are available right now.",
                    style: AppTextStyles.bodySmall),
              for (final v in _team)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Avatar(v.initials),
                  title: Text(v.name, style: AppTextStyles.title),
                  subtitle: Text(
                      [if (v.isLead) "Team lead", if (v.specialty != null) v.specialty!]
                          .join(" · "),
                      style: AppTextStyles.caption),
                  trailing: v.distanceKm == null
                      ? null
                      : Text("${v.distanceKm!.toStringAsFixed(1)} km",
                          style: AppTextStyles.caption),
                ),
            ]),
            if (_brief != null && _brief!.actions.isNotEmpty)
              section(
                "Plan",
                [
                  for (final (n, a) in _brief!.actions.indexed)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        SizedBox(
                            width: 24,
                            child: Text("${n + 1}.",
                                style:
                                    AppTextStyles.body.copyWith(color: AppColors.textMuted))),
                        Expanded(child: Text(a, style: AppTextStyles.body)),
                      ]),
                    ),
                  if (_brief!.deploymentStrategy.isNotEmpty)
                    Text(_brief!.deploymentStrategy, style: AppTextStyles.bodySmall),
                ],
                trailing: TextButton(
                    onPressed: _loading ? null : () => _fetch(refresh: true),
                    child: Text(_loading ? "Writing…" : "Rewrite")),
              ),
            section("Priority score", [
              Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
                Text(i.miraScore.round().toString(),
                    style: AppTextStyles.figure.copyWith(color: i.priority.color)),
                Text(" of 100", style: AppTextStyles.bodySmall),
                const Spacer(),
                Text("MIRA ${i.miraPhase}", style: AppTextStyles.caption),
              ]),
              const SizedBox(height: 12),
              _ScoreBar("Severity", i.severityScore, 40),
              _ScoreBar("Urgency", i.urgencyScore, 40),
              _ScoreBar("Vulnerability", i.vulnerabilityScore, 20),
              const SizedBox(height: 4),
              Text(i.aiReasoning, style: AppTextStyles.bodySmall),
              const SizedBox(height: 6),
              Text(
                  switch (i.aiMode) {
                    'gemini' => "Scored by Gemini",
                    'demo-seed' => "Demo incident",
                    _ when i.analysisPending =>
                      "Scored by keywords for now. Gemini will analyse it when it's available.",
                    _ => "Scored by keywords, because Gemini couldn't read it.",
                  },
                  style: AppTextStyles.caption),
            ]),
          ]),
        ),
        const Divider(),
        Padding(
          padding: const EdgeInsets.all(14),
          child: SizedBox(
            width: double.infinity,
            child: i.status == IncidentStatus.resolved
                ? OutlinedButton(onPressed: _busy ? null : _act, child: Text(action))
                : FilledButton(
                    onPressed: _busy || (open && _team.isEmpty) ? null : _act,
                    child: Text(_busy ? "Working…" : action)),
          ),
        ),
      ]),
    );
  }
}

class _ScoreBar extends StatelessWidget {
  final String label;
  final double value;
  final double max;
  const _ScoreBar(this.label, this.value, this.max);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(children: [
          SizedBox(width: 96, child: Text(label, style: AppTextStyles.bodySmall)),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(
                  value: (value / max).clamp(0, 1),
                  minHeight: 6,
                  color: AppColors.textSecondary,
                  backgroundColor: AppColors.backgroundTertiary),
            ),
          ),
          SizedBox(
              width: 56,
              child: Text("${value.round()}/${max.round()}",
                  textAlign: TextAlign.right, style: AppTextStyles.caption)),
        ]),
      );
}
