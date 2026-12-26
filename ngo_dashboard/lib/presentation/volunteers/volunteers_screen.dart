import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:syntropy/core/models/incident_model.dart';
import 'package:syntropy/core/services/api_service.dart';
import 'package:syntropy/core/theme/app_colors.dart';
import 'package:syntropy/core/theme/app_text_styles.dart';
import 'package:syntropy/presentation/common/ui.dart';
import 'package:syntropy/presentation/volunteers/volunteer_form.dart';
import 'package:url_launcher/url_launcher.dart';

class VolunteersScreen extends StatefulWidget {
  final List<VolunteerModel> volunteers;
  final Future<void> Function() onChanged;
  const VolunteersScreen({super.key, required this.volunteers, required this.onChanged});

  @override
  State<VolunteersScreen> createState() => _VolunteersScreenState();
}

class _VolunteersScreenState extends State<VolunteersScreen> {
  bool _availableOnly = false;
  String _query = "";
  bool _importing = false;

  Future<void> _form([VolunteerModel? v]) async {
    final changed = await showModalBottomSheet<bool>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        constraints: const BoxConstraints(maxWidth: 560),
        builder: (_) => VolunteerForm(volunteer: v));
    if (changed == true) await widget.onChanged();
  }

  Future<void> _import() async {
    final go = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Import volunteers"),
        content: SizedBox(
          width: 420,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(
                "Use an Excel or CSV file with one person per row and column titles in the first row: Name, Phone, Skill, Experience, Area, Languages, Equipment. Only Name is required.",
                style: AppTextStyles.body),
            const SizedBox(height: 8),
            Text("Everyone gets their own username and password. People already registered are skipped.",
                style: AppTextStyles.bodySmall),
            const SizedBox(height: 8),
            TextButton(
                onPressed: () => launchUrl(Uri.parse(ApiService.volunteerTemplateUrl)),
                child: const Text("Download a template")),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text("Cancel")),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text("Choose file")),
        ],
      ),
    );
    if (go != true) return;
    final f = (await FilePicker.platform.pickFiles(withData: true))?.files.singleOrNull;
    if (f?.bytes == null) return;
    setState(() => _importing = true);
    try {
      final r = await ApiService.importVolunteers(f!.bytes!, f.name);
      await widget.onChanged();
      if (!mounted) return;
      final added = (r['added'] as List).cast<Map>();
      await showCredentials(context, added.length == 1 ? "1 volunteer added" : "${added.length} volunteers added", [
        for (final p in added)
          (name: "${p['name']}", username: "${p['username']}", password: "${p['password']}")
      ], notes: [
        ...(r['skipped'] as List).map((s) => "Skipped. $s"),
        ...(r['notes'] as List).map((s) => "Check $s"),
      ]);
    } catch (e) {
      if (mounted) showToast(context, "$e", error: true);
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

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
      Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 16,
          runSpacing: 8,
          children: [
            Text("Volunteers", style: AppTextStyles.h1),
            Wrap(spacing: 8, children: [
              OutlinedButton(
                  onPressed: _importing ? null : _import,
                  child: Text(_importing ? "Importing…" : "Import")),
              FilledButton.icon(
                  onPressed: _form,
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text("Add")),
            ]),
          ]),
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
      if (widget.volunteers.isEmpty)
        EmptyState(
            icon: Icons.group_add_outlined,
            title: "No volunteers yet",
            message: "Add people one at a time, or import a spreadsheet. Each gets their own sign-in.",
            actionLabel: "Add volunteer",
            onAction: _form)
      else if (shown.isEmpty)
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
                onTap: () => _form(v),
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                leading: Avatar(v.initials),
                title: Text(v.name, style: AppTextStyles.title),
                subtitle: Text(
                    [if ((v.specialty ?? '').isNotEmpty) v.specialty!, if ((v.area ?? '').isNotEmpty) v.area!, "${v.missionsCompleted} missions done"].join(" · "),
                    style: AppTextStyles.caption),
                trailing: Tag(_state(v).$1, color: _state(v).$2),
              ),
            ],
          ]),
        ),
    ]);
  }
}
