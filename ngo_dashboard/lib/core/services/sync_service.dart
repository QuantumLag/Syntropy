import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:syntropy/core/services/api_service.dart';
import 'package:syntropy/core/services/local_db.dart';
import 'package:syntropy/core/services/session.dart';

/// One piece of work done on this device that the server hasn't confirmed yet.
class OutboxItem {
  final String id; // also sent to the server, which ignores repeats
  final int seq;
  final String ownerId; // volunteer who made it
  final String kind; // report | update | availability
  final DateTime createdAt;
  final Map<String, dynamic> payload;
  final String? fileName;
  int attempts;
  String? error; // set when the server refused it; needs the user's attention

  OutboxItem({
    required this.id,
    required this.seq,
    required this.ownerId,
    required this.kind,
    required this.createdAt,
    required this.payload,
    this.fileName,
    this.attempts = 0,
    this.error,
  });

  bool get failed => error != null;

  Map<String, dynamic> toJson() => {
        'id': id,
        'seq': seq,
        'owner': ownerId,
        'kind': kind,
        'created_at': createdAt.toUtc().toIso8601String(),
        'payload': payload,
        'file_name': fileName,
        'attempts': attempts,
        'error': error,
      };

  factory OutboxItem.fromJson(Map<String, dynamic> j) => OutboxItem(
        id: j['id'] as String,
        seq: j['seq'] as int,
        ownerId: j['owner'] as String,
        kind: j['kind'] as String,
        createdAt: DateTime.parse(j['created_at'] as String).toLocal(),
        payload: Map<String, dynamic>.from(j['payload'] as Map),
        fileName: j['file_name'] as String?,
        attempts: (j['attempts'] as int?) ?? 0,
        error: j['error'] as String?,
      );
}

typedef SendItem = Future<void> Function(OutboxItem item, List<int>? file);

/// Saves work to the device first, then sends it, oldest first, whenever the
/// server can be reached. An item is only removed after the server confirms it.
class SyncService extends ChangeNotifier with WidgetsBindingObserver {
  SyncService({SendItem? send}) : _send = send ?? _sendToServer;
  static final SyncService instance = SyncService();

  static const _maxServerErrors = 5;

  final SendItem _send;
  StreamSubscription<List<ConnectivityResult>>? _connectivity;
  Timer? _timer;
  Future<void>? _running;
  String? _sendingId;

  /// Whether the last attempt to reach the server worked.
  bool online = true;

  /// Sent, but not yet reflected in the data last loaded from the server.
  final List<OutboxItem> settling = [];

  bool get syncing => _running != null;
  bool isSending(OutboxItem i) => i.id == _sendingId;

  List<OutboxItem> get items {
    final all = <OutboxItem>[];
    for (final raw in LocalDb.outbox.values) {
      final i = OutboxItem.fromJson(Map<String, dynamic>.from(jsonDecode(raw) as Map));
      if (i.ownerId == Session.instance.volunteerId) all.add(i);
    }
    return all..sort((a, b) => a.seq.compareTo(b.seq));
  }

  void start() {
    WidgetsBinding.instance.addObserver(this);
    _connectivity ??= Connectivity().onConnectivityChanged.listen((r) {
      if (!r.contains(ConnectivityResult.none)) flush();
    });
    _timer ??= Timer.periodic(const Duration(seconds: 20), (_) => flush());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) flush();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _connectivity?.cancel();
    _timer?.cancel();
    super.dispose();
  }

  void setOnline(bool value) {
    if (online == value) return;
    online = value;
    notifyListeners();
    if (value) flush();
  }

  /// Returns once the item is safely on the device; sending happens after.
  Future<OutboxItem> add(String kind, Map<String, dynamic> payload,
      {String? fileName, List<int>? file}) async {
    final owned = LocalDb.outbox.values
        .map((r) => (jsonDecode(r) as Map)['seq'] as int)
        .fold<int>(0, max);
    final item = OutboxItem(
      id: _newId(),
      seq: owned + 1,
      ownerId: Session.instance.volunteerId,
      kind: kind,
      createdAt: DateTime.now(),
      payload: payload,
      fileName: fileName,
    );
    // Attachment first: a crash in between leaves an orphan file, not a report
    // whose photo is missing.
    if (file != null) {
      await LocalDb.attachments.put(item.id, Uint8List.fromList(file));
      await LocalDb.attachments.flush();
    }
    await _save(item);
    await LocalDb.outbox.flush();
    notifyListeners();
    unawaited(flush());
    return item;
  }

  Future<void> retry(OutboxItem item) async {
    item
      ..error = null
      ..attempts = 0;
    await _save(item);
    notifyListeners();
    await flush();
  }

  Future<void> discard(OutboxItem item) async {
    await _remove(item);
    notifyListeners();
  }

  /// Sends everything that is waiting. Safe to call at any time.
  Future<void> flush() => _running ??= _flush().whenComplete(() {
        _running = null;
        _sendingId = null;
        notifyListeners();
      });

  Future<void> _flush() async {
    await null; // let flush() record that we are running first
    while (true) {
      if (!Session.instance.isVolunteer || Session.instance.expired) return;
      final next = items.where((i) => !i.failed).firstOrNull;
      if (next == null) return;
      _sendingId = next.id;
      notifyListeners();
      try {
        final file = next.fileName == null ? null : await LocalDb.attachments.get(next.id);
        if (next.fileName != null && file == null) {
          throw ApiException("The attachment is no longer on this device.", 400);
        }
        await _send(next, file);
        settling.add(next);
        await _remove(next);
        online = true;
        notifyListeners();
      } on ApiException catch (e) {
        online = true;
        if (e.isAuth) {
          Session.instance.markExpired();
          return;
        }
        next.attempts++;
        if (e.isPermanent || next.attempts >= _maxServerErrors) next.error = e.message;
        await _save(next);
        // Refused: move on so one bad item can't hold up the rest.
        // Server trouble: stop and try again later.
        if (!next.failed) return;
      } catch (_) {
        online = false; // no signal, timeout, server off: keep it and wait
        return;
      }
    }
  }

  /// Everything unsent as one file, for someone else to carry to a coordinator.
  Future<Uint8List> exportBundle() async {
    final out = [];
    for (final i in items) {
      final file = i.fileName == null ? null : await LocalDb.attachments.get(i.id);
      out.add({
        'client_id': i.id,
        'kind': i.kind,
        'created_at': i.createdAt.toUtc().toIso8601String(),
        'payload': i.payload,
        if (file != null) 'file': {'name': i.fileName, 'data': base64Encode(file)},
      });
    }
    return utf8.encode(jsonEncode({
      'format': 'syntropy-bundle',
      'version': 1,
      'volunteer_id': Session.instance.volunteerId,
      'exported_at': DateTime.now().toUtc().toIso8601String(),
      'items': out,
    }));
  }

  Future<void> _save(OutboxItem i) => LocalDb.writeJson(LocalDb.outbox, i.id, i.toJson());

  Future<void> _remove(OutboxItem i) async {
    await LocalDb.outbox.delete(i.id);
    await LocalDb.attachments.delete(i.id);
  }

  static String _newId() {
    final r = Random.secure();
    return List.generate(32, (_) => r.nextInt(16).toRadixString(16)).join();
  }

  static Future<void> _sendToServer(OutboxItem i, List<int>? file) async {
    final p = i.payload;
    switch (i.kind) {
      case 'report':
        await ApiService.processReport(
          bytes: file!,
          fileName: i.fileName!,
          location: (p['location'] ?? '').toString(),
          notes: (p['notes'] ?? '').toString(),
          reportedBy: (p['reported_by'] ?? '').toString(),
          clientId: i.id,
          capturedAt: i.createdAt,
          latitude: (p['latitude'] as num?)?.toDouble(),
          longitude: (p['longitude'] as num?)?.toDouble(),
        );
      case 'update':
        await ApiService.postMissionUpdate(p['report_id'] as String,
            volunteerId: i.ownerId,
            status: p['status'] as String,
            note: p['note'] as String?,
            clientId: i.id,
            at: i.createdAt);
      case 'availability':
        await ApiService.setAvailability(i.ownerId, p['available'] == true);
    }
  }
}
