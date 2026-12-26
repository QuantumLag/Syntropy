import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:latlong2/latlong.dart';
import 'package:syntropy/core/models/incident_model.dart';
import 'package:syntropy/core/services/api_service.dart';
import 'package:syntropy/core/theme/app_colors.dart';
import 'package:syntropy/core/theme/app_text_styles.dart';
import 'package:syntropy/presentation/common/ui.dart';
import 'package:syntropy/presentation/map/location_picker.dart';

/// Shows sign-in details. This is the only time the password can be seen.
Future<void> showCredentials(BuildContext context, String title,
        List<({String name, String username, String password})> people,
        {List<String> notes = const []}) =>
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: SizedBox(
          width: 460,
          child: SingleChildScrollView(
            child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (people.isNotEmpty) ...[
                    Text(
                        "Copy ${people.length == 1 ? "this" : "these"} now. Passwords aren't shown again, but you can set a new one at any time.",
                        style: AppTextStyles.bodySmall),
                    const SizedBox(height: 16),
                  ],
                  for (final p in people)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(p.name, style: AppTextStyles.title),
                        SelectableText("${p.username}  /  ${p.password}", style: AppTextStyles.body),
                      ]),
                    ),
                  for (final n in notes)
                    Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(n, style: AppTextStyles.caption)),
                ]),
          ),
        ),
        actions: [
          if (people.isNotEmpty)
            OutlinedButton.icon(
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(
                      text: people
                          .map((p) => "${p.name}\tUsername: ${p.username}\tPassword: ${p.password}")
                          .join("\n")));
                  if (ctx.mounted) showToast(ctx, "Copied");
                },
                icon: const Icon(Icons.copy, size: 18),
                label: const Text("Copy")),
          FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text("Done")),
        ],
      ),
    );

/// Adds a volunteer, or edits [volunteer]. Returns true when something changed.
class VolunteerForm extends StatefulWidget {
  final VolunteerModel? volunteer;
  const VolunteerForm({super.key, this.volunteer});

  @override
  State<VolunteerForm> createState() => _VolunteerFormState();
}

class _VolunteerFormState extends State<VolunteerForm> {
  static const _skills = [
    "Health", "WASH", "Food", "Shelter", "Protection", "Education", "Logistics", //
  ];
  static const _levels = ["Beginner", "Intermediate", "Expert"];

  VolunteerModel? get v => widget.volunteer;

  late final _name = TextEditingController(text: v?.name);
  late final _phone = TextEditingController(text: v?.phone);
  late final _area = TextEditingController(text: v?.area);
  late final _languages = TextEditingController(text: v?.languages.join(", "));
  late final _assets = TextEditingController(text: v?.assets.join(", "));
  late final TextEditingController _detail;
  String? _skill;
  late String _level = switch ((v?.experienceLevel ?? '').toLowerCase()) {
    final l when l.contains('expert') || l.contains('professional') => "Expert",
    final l when l.contains('intermediate') => "Intermediate",
    _ => "Beginner",
  };
  LatLng? _picked;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    // Stored as "Health / Nursing". Anything else is kept as free text.
    final s = v?.specialty ?? '';
    _skill = _skills.where((k) => s == k || s.startsWith("$k / ")).firstOrNull;
    _detail = TextEditingController(
        text: _skill == null ? s : (s == _skill ? '' : s.substring(_skill!.length + 3)));
  }

  @override
  void dispose() {
    for (final c in [_name, _phone, _area, _languages, _assets, _detail]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _do(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } catch (e) {
      if (mounted) setState(() => _error = "$e");
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save() => _do(() async {
        List<String> list(TextEditingController c) =>
            c.text.split(",").map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
        final body = {
          'name': _name.text.trim(),
          'phone': _phone.text.trim(),
          'specialty': [?_skill, if (_detail.text.trim().isNotEmpty) _detail.text.trim()].join(" / "),
          'experience_level': _level,
          'location': _area.text.trim(),
          'languages': list(_languages),
          'available_assets': list(_assets),
          'latitude': _picked?.latitude,
          'longitude': _picked?.longitude,
        };
        if (v != null) {
          await ApiService.editVolunteer(v!.id, body);
        } else {
          final r = await ApiService.addVolunteer(body);
          if (!mounted) return;
          final u = r['volunteer'] as Map;
          await showCredentials(context, "Volunteer added", [
            (name: "${u['name']}", username: "${u['username']}", password: "${r['password']}")
          ]);
        }
        if (mounted) Navigator.pop(context, true);
      });

  Future<bool> _confirm(String title, String text, String action) async =>
      await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(title),
          content: Text(text),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text("Cancel")),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(action)),
          ],
        ),
      ) ==
      true;

  Future<void> _newPassword() async {
    if (!await _confirm("Set a new password?",
        "${v!.name} is signed out on every device and needs the new password.", "Set password")) {
      return;
    }
    await _do(() async {
      final r = await ApiService.resetVolunteerPassword(v!.id);
      if (!mounted) return;
      await showCredentials(context, "New password", [
        (name: v!.name, username: "${r['username']}", password: "${r['password']}")
      ]);
    });
  }

  Future<void> _remove() async {
    if (!await _confirm("Remove ${v!.name}?",
        "They can no longer sign in. Their past reports and updates are kept.", "Remove")) {
      return;
    }
    await _do(() async {
      await ApiService.removeVolunteer(v!.id);
      if (mounted) Navigator.pop(context, true);
    });
  }

  Future<void> _pickBase() async {
    final p = await pickLocation(context,
        title: "Where are they based?",
        start: _picked ?? (v?.latitude == null ? null : LatLng(v!.latitude!, v!.longitude!)));
    if (p != null) setState(() => _picked = p);
  }

  @override
  Widget build(BuildContext context) {
    Widget field(TextEditingController c, String label, {String? hint, TextInputType? type}) =>
        Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: TextField(
              controller: c,
              keyboardType: type,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(labelText: label, hintText: hint)),
        );
    final position = _picked != null
        ? "Spot marked on the map"
        : v == null || _area.text.trim() != (v!.area ?? '')
            ? "The area is looked up when you save"
            : v!.latitude != null
                ? "On the map${v!.locationMatch == null ? "" : ": ${v!.locationMatch}"}"
                : v!.locationPending
                    ? "Looking up this area…"
                    : "Not on the map, so distances aren't shown";
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(24, 20, 24, 24 + MediaQuery.viewInsetsOf(context).bottom),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(v == null ? "Add volunteer" : v!.name, style: AppTextStyles.h1),
          if (v?.username != null) ...[
            const SizedBox(height: 4),
            Text("Signs in as ${v!.username}", style: AppTextStyles.bodySmall),
          ],
          const SizedBox(height: 20),
          field(_name, "Name"),
          field(_phone, "Phone", type: TextInputType.phone),
          Text("Main skill", style: AppTextStyles.label),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final s in _skills)
              ChoiceChip(
                  label: Text(s),
                  selected: _skill == s,
                  onSelected: (on) => setState(() => _skill = on ? s : null)),
          ]),
          const SizedBox(height: 14),
          field(_detail, "Skill details", hint: "Nursing, water testing, driving…"),
          Text("Experience", style: AppTextStyles.label),
          const SizedBox(height: 8),
          Wrap(spacing: 8, children: [
            for (final l in _levels)
              ChoiceChip(
                  label: Text(l),
                  selected: _level == l,
                  onSelected: (_) => setState(() => _level = l)),
          ]),
          const SizedBox(height: 14),
          TextField(
              controller: _area,
              onChanged: (_) => setState(() => _picked = null),
              decoration: const InputDecoration(
                  labelText: "Based in", hintText: "Neighbourhood and town, e.g. Hebbal, Bengaluru")),
          Row(children: [
            Expanded(child: Text(position, style: AppTextStyles.caption)),
            TextButton(onPressed: _pickBase, child: const Text("Pick on map")),
          ]),
          const SizedBox(height: 6),
          field(_languages, "Languages", hint: "Separate with commas"),
          field(_assets, "Equipment", hint: "Separate with commas"),
          if (_error != null)
            Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(_error!,
                    style: AppTextStyles.bodySmall.copyWith(color: AppColors.accentRed))),
          FilledButton(
              onPressed: _busy ? null : _save,
              child: Text(_busy ? "Saving…" : (v == null ? "Add volunteer" : "Save"))),
          if (v != null) ...[
            const SizedBox(height: 10),
            OutlinedButton(
                onPressed: _busy ? null : _newPassword, child: const Text("Set new password")),
            TextButton(
                onPressed: _busy ? null : _remove,
                child: Text("Remove volunteer",
                    style: AppTextStyles.title.copyWith(color: AppColors.accentRed))),
          ],
        ]),
      ),
    );
  }
}
