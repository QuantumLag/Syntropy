import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:syntropy/core/services/api_service.dart';
import 'package:syntropy/core/theme/app_colors.dart';
import 'package:syntropy/core/theme/app_text_styles.dart';
import 'package:syntropy/presentation/auth/change_password.dart';
import 'package:syntropy/presentation/common/ui.dart';
import 'package:syntropy/presentation/map/location_picker.dart';
import 'package:syntropy/presentation/volunteers/volunteer_form.dart' show showCredentials;
import 'package:url_launcher/url_launcher.dart';

class AccountPanel extends StatelessWidget {
  final Map<String, dynamic> staff;
  const AccountPanel({super.key, required this.staff});

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const SectionTitle("Your account"),
      Panel(
        padding: EdgeInsets.zero,
        child: ListTile(
          title: Text("${staff['name'] ?? ''}", style: AppTextStyles.title),
          subtitle: Text(
            "${staff['username'] ?? ''}${staff['admin'] == true ? ' · Admin' : ''}",
            style: AppTextStyles.caption,
          ),
          trailing: TextButton(
            onPressed: () => showChangePassword(context),
            child: const Text("Change password"),
          ),
        ),
      ),
    ],
  );
}

/// Name, place and reach of the organisation.
class OrganisationPanel extends StatefulWidget {
  final Map<String, dynamic> organisation;
  final Future<void> Function() onSaved;
  const OrganisationPanel(this.organisation, {super.key, required this.onSaved});

  @override
  State<OrganisationPanel> createState() => _OrganisationPanelState();
}

class _OrganisationPanelState extends State<OrganisationPanel> {
  static const _reach = [15, 25, 40, 75, 150, 500, 0];
  late final _name = TextEditingController(text: "${widget.organisation['name'] ?? ''}");
  late final _area = TextEditingController(text: "${widget.organisation['area'] ?? ''}");
  late int _km = (widget.organisation['radius_km'] as num?)?.toInt() ?? 40;
  LatLng? _spot;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _area.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _busy = true);
    try {
      await ApiService.saveOrganisation({
        'name': _name.text,
        'area': _area.text,
        'radius_km': _km,
        if (_spot != null) 'latitude': _spot!.latitude,
        if (_spot != null) 'longitude': _spot!.longitude,
      });
      _spot = null;
      await widget.onSaved();
      if (mounted) showToast(context, "Organisation saved");
    } catch (e) {
      if (mounted) showToast(context, "$e", error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pick() async {
    final o = widget.organisation;
    final p = await pickLocation(
      context,
      title: "Centre of your area",
      start: _spot ?? LatLng((o['latitude'] as num).toDouble(), (o['longitude'] as num).toDouble()),
    );
    if (p != null) setState(() => _spot = p);
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const SectionTitle("Organisation"),
      Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _name,
              decoration: const InputDecoration(labelText: "Name"),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _area,
              decoration: const InputDecoration(labelText: "Where you work, for example a city"),
            ),
            const SizedBox(height: 14),
            DropdownButtonFormField<int>(
              initialValue: _km,
              decoration: const InputDecoration(labelText: "Distance you cover"),
              items: [
                for (final km in {..._reach, _km})
                  DropdownMenuItem(value: km, child: Text(km == 0 ? "Anywhere" : "Within $km km")),
              ],
              onChanged: (v) => _km = v!,
            ),
            const SizedBox(height: 10),
            Text(
              "Place names in reports are looked up here first, and incidents further away are marked.",
              style: AppTextStyles.caption,
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: [
                FilledButton(
                  onPressed: _busy ? null : _save,
                  child: Text(_busy ? "Saving…" : "Save"),
                ),
                TextButton(
                  onPressed: _pick,
                  child: Text(_spot == null ? "Set the centre on the map" : "Centre chosen"),
                ),
              ],
            ),
          ],
        ),
      ),
    ],
  );
}

/// People who can sign in to this dashboard.
class StaffPanel extends StatefulWidget {
  const StaffPanel({super.key});

  @override
  State<StaffPanel> createState() => _StaffPanelState();
}

class _StaffPanelState extends State<StaffPanel> {
  late Future<List<Map<String, dynamic>>> _staff = ApiService.staff();

  Future<void> _do(Future<void> Function() action) async {
    try {
      await action();
      if (mounted) setState(() => _staff = ApiService.staff());
    } catch (e) {
      if (mounted) showToast(context, "$e", error: true);
    }
  }

  Future<void> _add() async {
    final r = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => const _AddStaff(),
    );
    if (r == null || !mounted) return;
    setState(() => _staff = ApiService.staff());
    final s = r['staff'] as Map;
    await showCredentials(context, "Coordinator added", [
      (name: "${s['name']}", username: "${s['username']}", password: "${r['password']}"),
    ]);
  }

  Future<void> _reset(Map<String, dynamic> s) async {
    if (!await confirm(
      context,
      title: "Set a new password?",
      message: "${s['name']} is signed out on every device and needs the new password.",
      action: "Set password",
    )) {
      return;
    }
    await _do(() async {
      final r = await ApiService.resetStaffPassword("${s['id']}");
      if (!mounted) return;
      await showCredentials(context, "New password", [
        (name: "${s['name']}", username: "${r['username']}", password: "${r['password']}"),
      ]);
    });
  }

  Future<void> _remove(Map<String, dynamic> s) async {
    if (await confirm(
      context,
      title: "Remove ${s['name']}?",
      message: "They can no longer sign in. What they did stays in the activity list.",
      action: "Remove",
      danger: true,
    )) {
      await _do(() => ApiService.removeStaff("${s['id']}"));
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SectionTitle(
        "Coordinators",
        trailing: TextButton.icon(
          onPressed: _add,
          icon: const Icon(Icons.add, size: 18),
          label: const Text("Add"),
        ),
      ),
      Panel(
        padding: EdgeInsets.zero,
        child: FutureBuilder(
          future: _staff,
          builder: (context, snap) {
            if (!snap.hasData) {
              return Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  snap.hasError ? "${snap.error}" : "Loading…",
                  style: AppTextStyles.bodySmall,
                ),
              );
            }
            return Column(
              children: [
                for (final (k, s) in snap.data!.indexed) ...[
                  if (k > 0) const Divider(),
                  ListTile(
                    title: Text("${s['name']}", style: AppTextStyles.title),
                    subtitle: Text(
                      [
                        "${s['username']}",
                        if (s['admin'] == true) "Admin",
                        s['last_sign_in'] == null
                            ? "Never signed in"
                            : "Signed in ${timeAgo(DateTime.parse("${s['last_sign_in']}").toLocal())}",
                      ].join(" · "),
                      style: AppTextStyles.caption,
                    ),
                    trailing: PopupMenuButton<VoidCallback>(
                      tooltip: "Manage",
                      onSelected: (f) => f(),
                      itemBuilder: (_) => [
                        PopupMenuItem(value: () => _reset(s), child: const Text("New password")),
                        PopupMenuItem(
                          value: () =>
                              _do(() => ApiService.setAdmin("${s['id']}", s['admin'] != true)),
                          child: Text(s['admin'] == true ? "Remove admin rights" : "Make admin"),
                        ),
                        PopupMenuItem(value: () => _remove(s), child: const Text("Remove")),
                      ],
                    ),
                  ),
                ],
              ],
            );
          },
        ),
      ),
    ],
  );
}

class _AddStaff extends StatefulWidget {
  const _AddStaff();

  @override
  State<_AddStaff> createState() => _AddStaffState();
}

class _AddStaffState extends State<_AddStaff> {
  final _name = TextEditingController();
  final _user = TextEditingController();
  bool _admin = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _user.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    if (_name.text.trim().isEmpty) {
      setState(() => _error = "Enter a name.");
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final r = await ApiService.addStaff(_name.text, _user.text, _admin);
      if (mounted) Navigator.pop(context, r);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = "$e";
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text("Add a coordinator"),
    content: SizedBox(
      width: 380,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text("They get a password that is shown once.", style: AppTextStyles.bodySmall),
            const SizedBox(height: 14),
            TextField(
              controller: _name,
              decoration: const InputDecoration(labelText: "Name"),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _user,
              decoration: const InputDecoration(labelText: "Username"),
            ),
            const SizedBox(height: 6),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: _admin,
              onChanged: (v) => setState(() => _admin = v!),
              title: Text("Admin", style: AppTextStyles.body),
              subtitle: Text(
                "Can manage coordinators, backups and the organisation",
                style: AppTextStyles.caption,
              ),
            ),
            if (_error != null) ErrorText(_error!),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: const Text("Cancel")),
      FilledButton(onPressed: _busy ? null : _add, child: const Text("Add")),
    ],
  );
}

class ExportPanel extends StatelessWidget {
  final bool backups;
  const ExportPanel({super.key, required this.backups});

  Future<void> _get(BuildContext context, String kind) async {
    try {
      await launchUrl(await ApiService.exportLink(kind), mode: LaunchMode.externalApplication);
    } catch (e) {
      if (context.mounted) showToast(context, "$e", error: true);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const SectionTitle("Download your data"),
      Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                OutlinedButton(
                  onPressed: () => _get(context, "incidents.csv"),
                  child: const Text("Incidents (spreadsheet)"),
                ),
                OutlinedButton(
                  onPressed: () => _get(context, "volunteers.csv"),
                  child: const Text("Volunteers (spreadsheet)"),
                ),
                if (backups)
                  OutlinedButton(
                    onPressed: () => _get(context, "backup.zip"),
                    child: const Text("Full backup"),
                  ),
              ],
            ),
            if (backups) ...[
              const SizedBox(height: 12),
              Text(
                "The server keeps a copy for each of the last 14 days. Download a full backup now and then and keep it on another device, in case this one is lost. It contains personal details.",
                style: AppTextStyles.bodySmall,
              ),
            ],
          ],
        ),
      ),
    ],
  );
}

/// Who did what, newest first.
class ActivityPanel extends StatefulWidget {
  const ActivityPanel({super.key});

  @override
  State<ActivityPanel> createState() => _ActivityPanelState();
}

class _ActivityPanelState extends State<ActivityPanel> {
  int _limit = 8;
  late Future<List<Map<String, dynamic>>> _entries = ApiService.activity(_limit);

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const SectionTitle("Recent activity"),
      Panel(
        child: FutureBuilder(
          future: _entries,
          builder: (context, snap) {
            final entries = snap.data;
            if (entries == null || entries.isEmpty) {
              return Text(
                snap.hasError
                    ? "${snap.error}"
                    : entries == null
                    ? "Loading…"
                    : "Nothing has been changed yet.",
                style: AppTextStyles.bodySmall,
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final e in entries)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text.rich(
                            TextSpan(
                              children: [
                                TextSpan(
                                  text: "${e['who']}  ",
                                  style: AppTextStyles.bodySmall.copyWith(
                                    color: AppColors.textPrimary,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                TextSpan(
                                  text:
                                      "${e['action']}${'${e['target']}'.isEmpty ? '' : ': ${e['target']}'}",
                                  style: AppTextStyles.bodySmall,
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Text(
                          timeAgo(DateTime.parse("${e['at']}").toLocal()),
                          style: AppTextStyles.micro,
                        ),
                      ],
                    ),
                  ),
                if (entries.length >= _limit)
                  TextButton(
                    onPressed: () => setState(() {
                      _limit = _limit < 50 ? 50 : _limit + 100;
                      _entries = ApiService.activity(_limit);
                    }),
                    child: const Text("Show more"),
                  ),
              ],
            );
          },
        ),
      ),
    ],
  );
}
