import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:syntropy/core/models/incident_model.dart';
import 'package:syntropy/core/services/api_service.dart';
import 'package:syntropy/core/theme/app_colors.dart';
import 'package:syntropy/core/theme/app_text_styles.dart';
import 'package:syntropy/presentation/common/ui.dart';
import 'package:url_launcher/url_launcher.dart';

class VaultScreen extends StatefulWidget {
  final List<ReportFile> files;
  final Future<void> Function() onRefresh;
  const VaultScreen({super.key, required this.files, required this.onRefresh});

  @override
  State<VaultScreen> createState() => _VaultScreenState();
}

class _VaultScreenState extends State<VaultScreen> {
  static const _types = [
    (null, "All"),
    ("image", "Photos"),
    ("audio", "Audio"),
    ("pdf", "PDFs"),
    ("form", "Notes and forms"),
  ];

  String? _type;
  String _query = "";
  bool _importing = false;

  Future<void> _open(ReportFile f) =>
      launchUrl(Uri.parse(ApiService.downloadUrl(f)), webOnlyWindowName: '_blank');

  Future<void> _import() async {
    final r = await FilePicker.platform.pickFiles(withData: true);
    final f = r?.files.singleOrNull;
    if (f?.bytes == null) return;
    setState(() => _importing = true);
    try {
      final d = await ApiService.importBundle(f!.bytes!, f.name);
      await widget.onRefresh();
      if (!mounted) return;
      final errors = (d['errors'] as List).cast<String>();
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text("Imported from ${d['volunteer']}"),
          content: Text([
            "${d['imported']} new",
            "${d['duplicates']} already received",
            if (errors.isNotEmpty) "${errors.length} couldn't be added:\n${errors.join('\n')}",
          ].join("\n")),
          actions: [FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text("Done"))],
        ),
      );
    } catch (e) {
      if (mounted) showToast(context, "$e", error: true);
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final files = widget.files
        .where((f) =>
            (_type == null || f.fileType == _type) &&
            f.name.toLowerCase().contains(_query.toLowerCase()))
        .toList();
    return ListView(padding: const EdgeInsets.all(24), children: [
      Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 16,
          runSpacing: 12,
          children: [
            Text("Files", style: AppTextStyles.h1),
            Tooltip(
              message: "Add reports a volunteer saved to a file while they had no signal",
              child: OutlinedButton.icon(
                  onPressed: _importing ? null : _import,
                  icon: const Icon(Icons.download_outlined, size: 20),
                  label: Text(_importing ? "Importing…" : "Import from volunteer")),
            ),
          ]),
      const SizedBox(height: 16),
      TextField(
        onChanged: (v) => setState(() => _query = v),
        decoration: const InputDecoration(
            hintText: "Search files", prefixIcon: Icon(Icons.search, color: AppColors.textMuted)),
      ),
      const SizedBox(height: 12),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final (t, label) in _types)
          ChoiceChip(
              label: Text(label),
              labelStyle: AppTextStyles.label
                  .copyWith(color: t == _type ? AppColors.accent : AppColors.textSecondary),
              selected: t == _type,
              onSelected: (_) => setState(() => _type = t)),
      ]),
      const SizedBox(height: 16),
      if (files.isEmpty)
        const EmptyState(
            icon: Icons.folder_off_outlined,
            title: "No files found",
            message: "Try a different search or file type.")
      else
        Panel(
          padding: EdgeInsets.zero,
          child: Column(children: [
            for (final (k, f) in files.indexed) ...[
              if (k > 0) const Divider(indent: 56),
              ListTile(
                onTap: () => _open(f),
                leading: Icon(
                    switch (f.fileType) {
                      'image' => Icons.image_outlined,
                      'audio' => Icons.mic_none,
                      'pdf' => Icons.picture_as_pdf_outlined,
                      _ => Icons.description_outlined,
                    },
                    color: AppColors.textMuted),
                title: Text(f.name,
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.title),
                subtitle: Text(
                    [
                      DateFormat('d MMM, HH:mm').format(f.uploadedAt),
                      if (f.sizeBytes != null) "${(f.sizeBytes! / 1024).ceil()} KB",
                    ].join(" · "),
                    style: AppTextStyles.caption),
                trailing: f.linkedIncidentId == null
                    ? Text("Not processed", style: AppTextStyles.caption)
                    : const Icon(Icons.open_in_new, size: 18, color: AppColors.textMuted),
              ),
            ],
          ]),
        ),
    ]);
  }
}
