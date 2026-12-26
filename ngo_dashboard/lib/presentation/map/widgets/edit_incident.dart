import 'package:flutter/material.dart';
import 'package:syntropy/core/models/incident_model.dart';
import 'package:syntropy/core/services/api_service.dart';

/// Lets a coordinator correct what the analysis got wrong. Returns only what changed.
Future<Map<String, dynamic>?> editIncident(BuildContext context, IncidentModel incident) =>
    showDialog<Map<String, dynamic>>(context: context, builder: (_) => _EditIncident(incident));

class _EditIncident extends StatefulWidget {
  final IncidentModel incident;
  const _EditIncident(this.incident);

  @override
  State<_EditIncident> createState() => _EditIncidentState();
}

class _EditIncidentState extends State<_EditIncident> {
  // The middle of each level's range.
  static const _scores = {
    PriorityLevel.p1: 9.0,
    PriorityLevel.p2: 7.5,
    PriorityLevel.p3: 6.0,
    PriorityLevel.p4: 4.0,
    PriorityLevel.p5: 2.0,
  };
  late UNCluster _need = widget.incident.cluster;
  late PriorityLevel _priority = widget.incident.priority;
  late final _situation = TextEditingController(text: widget.incident.description);
  late final _gap = TextEditingController(text: widget.incident.gapAnalysis ?? "");

  @override
  void dispose() {
    _situation.dispose();
    _gap.dispose();
    super.dispose();
  }

  void _save() {
    final i = widget.incident;
    Navigator.pop(context, {
      if (_need != i.cluster) 'un_cluster': ApiService.clusterName(_need),
      if (_priority != i.priority) 'priority_score': _scores[_priority],
      if (_situation.text.trim() != i.description) 'raw_transcription': _situation.text,
      if (_gap.text.trim() != (i.gapAnalysis ?? "")) 'gap_analysis': _gap.text,
    });
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text("Edit incident"),
        content: SizedBox(
          width: 460,
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const SizedBox(height: 6),
              DropdownButtonFormField<UNCluster>(
                initialValue: _need,
                decoration: const InputDecoration(labelText: "Type of need"),
                items: [
                  for (final c in UNCluster.values) DropdownMenuItem(value: c, child: Text(c.label))
                ],
                onChanged: (v) => _need = v!,
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<PriorityLevel>(
                initialValue: _priority,
                decoration: const InputDecoration(labelText: "Priority"),
                items: [
                  for (final p in PriorityLevel.values)
                    DropdownMenuItem(value: p, child: Text(p.label))
                ],
                onChanged: (v) => _priority = v!,
              ),
              const SizedBox(height: 14),
              TextField(
                  controller: _situation,
                  minLines: 3,
                  maxLines: 8,
                  decoration: const InputDecoration(labelText: "Situation")),
              const SizedBox(height: 14),
              TextField(
                  controller: _gap,
                  minLines: 2,
                  maxLines: 4,
                  decoration: const InputDecoration(labelText: "What's needed")),
            ]),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text("Cancel")),
          FilledButton(onPressed: _save, child: const Text("Save")),
        ],
      );
}
