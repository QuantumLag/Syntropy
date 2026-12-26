import 'dart:async';
import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:syntropy/core/models/incident_model.dart';
import 'package:syntropy/core/services/local_db.dart';
import 'package:syntropy/core/services/sync_service.dart';
import 'package:syntropy/core/theme/app_colors.dart';
import 'package:syntropy/core/theme/app_text_styles.dart';
import 'package:syntropy/presentation/common/ui.dart';
import 'package:syntropy/presentation/volunteer_portal/volunteer_portal.dart';

/// Writes a field report. Saving never needs a connection: the report goes to the
/// phone's outbox and SyncService delivers it.
class ReportScreen extends StatefulWidget {
  final VolunteerModel me;
  const ReportScreen({super.key, required this.me});

  @override
  State<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends State<ReportScreen> {
  static const _maxBytes = 20 * 1024 * 1024;

  final _what = TextEditingController();
  final _where = TextEditingController();
  Uint8List? _file;
  String? _fileName;
  Position? _gps;
  bool _locating = false;
  String? _gpsError;
  bool _saving = false;

  bool get _isImage =>
      RegExp(r'\.(jpe?g|png|webp|gif|bmp)$', caseSensitive: false).hasMatch(_fileName ?? '');
  bool get _ready => _what.text.trim().isNotEmpty || _file != null;

  @override
  void initState() {
    super.initState();
    // Phones may close the app while the camera is open, so keep a draft.
    final draft = LocalDb.readJson(LocalDb.settings, 'draft');
    _what.text = (draft?['what'] ?? '').toString();
    _where.text = (draft?['where'] ?? '').toString();
    _what.addListener(_saveDraft);
    _where.addListener(_saveDraft);
    _recoverPhoto();
    _locate(ask: false);
  }

  @override
  void dispose() {
    _what.dispose();
    _where.dispose();
    super.dispose();
  }

  void _saveDraft() {
    LocalDb.writeJson(LocalDb.settings, 'draft', {'what': _what.text, 'where': _where.text});
    setState(() {});
  }

  Future<void> _recoverPhoto() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    final lost = (await ImagePicker().retrieveLostData()).file;
    if (lost != null) await _attach(lost.name, await lost.readAsBytes());
  }

  Future<void> _attach(String name, Uint8List bytes) async {
    if (!mounted) return;
    if (bytes.length > _maxBytes) {
      showToast(context, "That file is larger than 20 MB. Choose a smaller one.", error: true);
      return;
    }
    setState(() {
      _fileName = name;
      _file = bytes;
    });
  }

  Future<void> _photo(ImageSource source) async {
    try {
      // Reduced to a few hundred KB so it gets through on a weak signal.
      final x = await ImagePicker()
          .pickImage(source: source, maxWidth: 1600, maxHeight: 1600, imageQuality: 70);
      if (x != null) await _attach(x.name, await x.readAsBytes());
    } catch (_) {
      if (mounted) showToast(context, "Couldn't open the camera or photos.", error: true);
    }
  }

  Future<void> _pickFile() async {
    final r = await FilePicker.platform.pickFiles(
        withData: true,
        type: FileType.custom,
        allowedExtensions: const [
          'jpg', 'jpeg', 'png', 'webp', 'mp3', 'wav', 'ogg', 'flac', 'm4a', 'aac', //
          'pdf', 'txt', 'md', 'csv',
        ]);
    final f = r?.files.singleOrNull;
    if (f?.bytes != null) await _attach(f!.name, f.bytes!);
  }

  /// GPS works without a data connection.
  Future<void> _locate({bool ask = true}) async {
    try {
      var p = await Geolocator.checkPermission();
      if (p == LocationPermission.denied && ask) p = await Geolocator.requestPermission();
      if (p == LocationPermission.denied || p == LocationPermission.deniedForever) {
        if (ask && mounted) {
          setState(() => _gpsError = "Location is turned off for this app. Describe the place instead.");
        }
        return;
      }
      if (!mounted) return;
      setState(() {
        _locating = true;
        _gpsError = null;
      });
      final pos = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(timeLimit: Duration(seconds: 45)));
      if (mounted) setState(() => _gps = pos);
    } catch (_) {
      if (ask && mounted) {
        setState(() => _gpsError = "Couldn't find your position. Try again outside, or describe the place.");
      }
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  Future<void> _submit() async {
    setState(() => _saving = true);
    final what = _what.text.trim();
    try {
      await SyncService.instance.add(
        'report',
        {
          'location': _where.text.trim(),
          'reported_by': widget.me.name,
          if (_file != null) 'notes': what,
          if (_gps != null) ...{'latitude': _gps!.latitude, 'longitude': _gps!.longitude},
        },
        fileName: _file == null ? 'field-note.txt' : _fileName,
        file: _file ?? utf8.encode(what),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      showToast(context, "Couldn't save the report. This phone may be out of storage.",
          error: true);
      return;
    }
    _what.removeListener(_saveDraft);
    _where.removeListener(_saveDraft);
    await LocalDb.settings.delete('draft');
    if (mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    return PhonePage(
      child: Scaffold(
        backgroundColor: AppColors.backgroundSecondary,
        appBar: AppBar(title: const Text("New report")),
        body: ListView(padding: const EdgeInsets.all(20), children: [
          Text("What's happening?", style: AppTextStyles.h3),
          const SizedBox(height: 8),
          TextField(
            controller: _what,
            minLines: 4,
            maxLines: 10,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
                hintMaxLines: 4,
                hintText: "How many people are affected, since when, and what they need most"),
          ),
          const SizedBox(height: 24),
          Text("Photo or file", style: AppTextStyles.h3),
          const SizedBox(height: 8),
          if (_file == null)
            Row(children: [
              for (final (icon, label, action) in [
                (Icons.photo_camera_outlined, "Camera", () => _photo(ImageSource.camera)),
                (Icons.photo_library_outlined, "Photos", () => _photo(ImageSource.gallery)),
                (Icons.attach_file, "File", _pickFile),
              ]) ...[
                if (label != "Camera") const SizedBox(width: 10),
                Expanded(
                  child: Panel(
                    onTap: action,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: Column(children: [
                      Icon(icon, color: AppColors.accent),
                      const SizedBox(height: 6),
                      Text(label, style: AppTextStyles.label),
                    ]),
                  ),
                ),
              ],
            ])
          else
            Panel(
              padding: const EdgeInsets.all(10),
              child: Row(children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: SizedBox(
                    width: 64,
                    height: 64,
                    child: _isImage
                        ? Image.memory(_file!, fit: BoxFit.cover, cacheWidth: 192)
                        : const ColoredBox(
                            color: AppColors.backgroundTertiary,
                            child: Icon(Icons.insert_drive_file_outlined)),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(_fileName!,
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.title),
                  Text("${(_file!.length / 1024).ceil()} KB", style: AppTextStyles.caption),
                ])),
                IconButton(
                    tooltip: "Remove",
                    onPressed: () => setState(() => _file = _fileName = null),
                    icon: const Icon(Icons.close)),
              ]),
            ),
          const SizedBox(height: 24),
          Text("Where?", style: AppTextStyles.h3),
          const SizedBox(height: 8),
          TextField(
            controller: _where,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(hintText: "Landmark, street or camp block"),
          ),
          const SizedBox(height: 10),
          Row(children: [
            Icon(_gps != null ? Icons.my_location : Icons.location_searching,
                size: 18, color: _gps != null ? AppColors.accentGreen : AppColors.textMuted),
            const SizedBox(width: 10),
            Expanded(
                child: Text(
                    _gps != null
                        ? "GPS position added, accurate to ${_gps!.accuracy.round()} m"
                        : _locating
                            ? "Finding your position…"
                            : _gpsError ?? "Add your GPS position so the team can find it",
                    style: AppTextStyles.bodySmall)),
            if (_gps == null && !_locating)
              TextButton(onPressed: _locate, child: const Text("Add"))
            else if (_gps != null)
              TextButton(onPressed: () => setState(() => _gps = null), child: const Text("Remove")),
          ]),
        ]),
        bottomNavigationBar: DecoratedBox(
          decoration: const BoxDecoration(
              color: AppColors.backgroundSecondary,
              border: Border(top: BorderSide(color: AppColors.borderSubtle))),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: FilledButton(
                  onPressed: _ready && !_saving ? _submit : null,
                  child: Text(_saving ? "Saving…" : "Send report")),
            ),
          ),
        ),
      ),
    );
  }
}
