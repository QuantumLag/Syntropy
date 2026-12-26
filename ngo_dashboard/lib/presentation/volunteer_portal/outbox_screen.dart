import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';
import 'package:syntropy/core/models/incident_model.dart';
import 'package:syntropy/core/services/session.dart';
import 'package:syntropy/core/services/sync_service.dart';
import 'package:syntropy/core/services/volunteer_repo.dart';
import 'package:syntropy/core/theme/app_colors.dart';
import 'package:syntropy/core/theme/app_text_styles.dart';
import 'package:syntropy/presentation/common/ui.dart';
import 'package:syntropy/presentation/volunteer_portal/volunteer_portal.dart';

/// Everything saved on this phone that hasn't reached the server.
class OutboxScreen extends StatelessWidget {
  final SyncService sync;
  const OutboxScreen({super.key, required this.sync});

  Future<void> _export(BuildContext context) async {
    try {
      final stamp = DateFormat('yyyyMMdd-HHmm').format(DateTime.now());
      final name =
          "syntropy-${Session.instance.volunteer?['username'] ?? 'volunteer'}-$stamp.syntropy";
      await SharePlus.instance.share(ShareParams(
        files: [XFile.fromData(await sync.exportBundle(), mimeType: 'application/octet-stream', name: name)],
        fileNameOverrides: [name],
      ));
    } catch (_) {
      if (context.mounted) showToast(context, "Couldn't create the file.", error: true);
    }
  }

  Future<void> _discard(BuildContext context, OutboxItem i) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Delete this item?"),
        content: const Text("It hasn't been sent, so it can't be recovered."),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text("Keep")),
          FilledButton(
              style: FilledButton.styleFrom(backgroundColor: AppColors.accentRed),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text("Delete")),
        ],
      ),
    );
    if (ok == true) await sync.discard(i);
  }

  (IconData, String, String) _describe(OutboxItem i) {
    final p = i.payload;
    if (i.kind == 'report') {
      final where = (p['location'] ?? '').toString();
      return (Icons.description_outlined, "Field report", where.isEmpty ? i.fileName ?? '' : where);
    }
    if (i.kind == 'availability') {
      return (Icons.toggle_on_outlined, "Availability", p['available'] == true ? "Available" : "Off duty");
    }
    final data = VolunteerRepo.cached(i.ownerId);
    final place = [...?data?.missions, ...?data?.nearby]
        .where((m) => m.incident.reportId == p['report_id'])
        .firstOrNull
        ?.incident
        .location;
    final u = MissionUpdate(
        volunteerId: '', volunteerName: '', status: p['status'] as String, at: i.createdAt);
    return (Icons.assignment_outlined, u.label, place ?? "Mission");
  }

  @override
  Widget build(BuildContext context) {
    return PhonePage(
      child: ListenableBuilder(
        listenable: sync,
        builder: (context, _) {
          final items = sync.items;
          return Scaffold(
            appBar: AppBar(title: const Text("Waiting to send"), actions: [
              if (items.isNotEmpty)
                TextButton(
                    onPressed: sync.syncing ? null : sync.flush, child: const Text("Send now")),
              const SizedBox(width: 8),
            ]),
            body: items.isEmpty
                ? const EmptyState(
                    icon: Icons.cloud_done_outlined,
                    title: "Everything has been sent",
                    message: "Your coordinator has all your reports and updates.")
                : ListView(padding: const EdgeInsets.all(16), children: [
                    Text(
                        "These are saved on this phone and send automatically, in order, "
                        "while the app is open and has a connection.",
                        style: AppTextStyles.bodySmall),
                    const SizedBox(height: 16),
                    Panel(
                      padding: EdgeInsets.zero,
                      child: Column(children: [
                        for (final (k, i) in items.indexed) ...[
                          if (k > 0) const Divider(indent: 16),
                          _row(context, i),
                        ],
                      ]),
                    ),
                    const SizedBox(height: 24),
                    const SectionTitle("No signal for a while?"),
                    Text(
                        "Save these items as a file and hand it over by USB, memory card or "
                        "Bluetooth. A coordinator can import it. Nothing is counted twice if this "
                        "phone sends the items later.",
                        style: AppTextStyles.bodySmall),
                    const SizedBox(height: 12),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: OutlinedButton.icon(
                          onPressed: () => _export(context),
                          icon: const Icon(Icons.ios_share, size: 20),
                          label: const Text("Save as file")),
                    ),
                  ]),
          );
        },
      ),
    );
  }

  Widget _row(BuildContext context, OutboxItem i) {
    final (icon, title, detail) = _describe(i);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(icon, color: AppColors.textMuted),
          const SizedBox(width: 14),
          Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: AppTextStyles.title),
            Text([if (detail.isNotEmpty) detail, timeAgo(i.createdAt)].join(" · "),
                style: AppTextStyles.caption),
          ])),
          if (sync.isSending(i))
            const Padding(
                padding: EdgeInsets.all(12),
                child: SizedBox(
                    width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)))
          else
            IconButton(
                tooltip: "Delete",
                onPressed: () => _discard(context, i),
                icon: const Icon(Icons.delete_outline, color: AppColors.textMuted)),
        ]),
        if (i.failed)
          Padding(
            padding: const EdgeInsets.only(left: 38),
            child: Row(children: [
              Expanded(
                  child: Text(i.error!,
                      style: AppTextStyles.bodySmall.copyWith(color: AppColors.accentRed))),
              TextButton(onPressed: () => sync.retry(i), child: const Text("Try again")),
            ]),
          ),
      ]),
    );
  }
}
