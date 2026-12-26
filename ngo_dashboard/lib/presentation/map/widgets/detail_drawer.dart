import 'package:flutter/material.dart';
import 'package:syntropy/core/models/incident_model.dart';
import 'package:syntropy/core/services/api_service.dart';
import 'package:syntropy/core/theme/app_colors.dart';
import 'package:syntropy/core/theme/app_text_styles.dart';
import 'package:syntropy/presentation/common/ui.dart';

/// Everything about one incident, ending in the one action it needs next.
class DetailDrawer extends StatefulWidget {
  final IncidentModel incident;
  final VoidCallback onClose;
  final Future<void> Function(List<VolunteerModel> team) onDeploy;
  final Future<void> Function(String status) onStatusChange;

  const DetailDrawer({
    super.key,
    required this.incident,
    required this.onClose,
    required this.onDeploy,
    required this.onStatusChange,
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
            Align(
                alignment: Alignment.centerLeft, child: Tag(i.status.label, color: i.status.color)),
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
                Text("Finding the nearest volunteers with the right skills…",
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
                  trailing: Text("${v.distanceKm.toStringAsFixed(1)} km",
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
                    _ => "Scored by keywords. Add a Gemini key for full analysis.",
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
