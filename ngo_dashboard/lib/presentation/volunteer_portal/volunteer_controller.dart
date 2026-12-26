import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:syntropy/core/models/incident_model.dart';
import 'package:syntropy/core/services/api_service.dart';
import 'package:syntropy/core/services/session.dart';
import 'package:syntropy/core/services/sync_service.dart';
import 'package:syntropy/core/services/volunteer_repo.dart';

/// Data behind the volunteer app: last known server state plus unsent local work.
class VolunteerController extends ChangeNotifier {
  final SyncService sync;
  final String id;
  VolunteerData? _base;
  bool loading = false;
  String? error;
  Timer? _timer;
  int _settled = 0;

  VolunteerController({SyncService? sync})
      : sync = sync ?? SyncService.instance,
        id = Session.instance.volunteerId {
    _base = VolunteerRepo.cached(id);
    this.sync.addListener(_onSync);
    _timer = Timer.periodic(const Duration(seconds: 30), (_) => refresh());
    refresh();
  }

  VolunteerData? get data => _base?.withLocalChanges([...sync.settling, ...sync.items]);

  VolunteerModel get me =>
      data?.me ?? ApiService.volunteerFromJson(Session.instance.volunteer ?? {'id': id});

  VolunteerMission? mission(String reportId) =>
      data?.missions.where((m) => m.incident.reportId == reportId).firstOrNull;

  Set<String> get waitingIds => {for (final i in sync.items) i.id};

  void _onSync() {
    notifyListeners();
    // Something was just delivered: fetch the server's view of it.
    if (!sync.syncing && sync.settling.length > _settled) {
      _settled = sync.settling.length;
      refresh();
    }
  }

  Future<void> refresh() async {
    if (loading) return;
    loading = true;
    notifyListeners();
    final delivered = [...sync.settling];
    try {
      _base = await VolunteerRepo.refresh(id);
      error = null;
      sync.settling.removeWhere(delivered.contains);
      _settled = sync.settling.length;
    } catch (e) {
      error = e.toString();
    } finally {
      loading = false;
      if (!_disposed) notifyListeners();
    }
  }

  Future<void> postUpdate(String reportId, String status, {String? note}) => sync.add('update', {
        'report_id': reportId,
        'status': status,
        if (note != null && note.isNotEmpty) 'note': note,
      });

  Future<void> setAvailable(bool v) => sync.add('availability', {'available': v});

  bool _disposed = false;
  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    sync.removeListener(_onSync);
    super.dispose();
  }
}
