import 'package:syntropy/core/models/incident_model.dart';
import 'package:syntropy/core/services/api_service.dart';
import 'package:syntropy/core/services/local_db.dart';
import 'package:syntropy/core/services/sync_service.dart';

/// Everything the volunteer app shows, as last seen from the server.
class VolunteerData {
  final VolunteerModel me;
  final List<VolunteerMission> missions;
  final List<VolunteerMission> nearby;
  final Map<String, BriefingResult> briefings;
  final DateTime fetchedAt;

  VolunteerData(this.me, this.missions, this.nearby, this.briefings, this.fetchedAt);

  factory VolunteerData.fromJson(Map<String, dynamic> j) {
    List<VolunteerMission> list(String k) => ((j[k] as List?) ?? [])
        .map((m) => VolunteerMission.fromJson(Map<String, dynamic>.from(m as Map)))
        .toList();
    return VolunteerData(
      ApiService.volunteerFromJson(Map<String, dynamic>.from(j['me'] as Map)),
      list('missions'),
      list('nearby'),
      {
        for (final e in ((j['briefings'] as Map?) ?? {}).entries)
          e.key.toString(): BriefingResult.fromJson(Map<String, dynamic>.from(e.value as Map)),
      },
      DateTime.parse(j['at'] as String).toLocal(),
    );
  }

  /// Applies work that hasn't reached the server (or this snapshot) yet, so the
  /// screen always matches what the volunteer has done.
  VolunteerData withLocalChanges(Iterable<OutboxItem> items) {
    var me = this.me;
    var missions = this.missions;
    var nearby = this.nearby;
    for (final i in items) {
      if (i.failed) continue;
      if (i.kind == 'availability') {
        me = me.withStatus(i.payload['available'] == true ? 'available' : 'off_duty');
      } else if (i.kind == 'update') {
        final update = MissionUpdate(
          volunteerId: me.id,
          volunteerName: me.name,
          status: i.payload['status'] as String,
          note: i.payload['note'] as String?,
          at: i.createdAt,
          clientId: i.id,
        );
        VolunteerMission apply(VolunteerMission m) =>
            m.incident.reportId == i.payload['report_id'] ? m.withUpdate(update) : m;
        missions = missions.map(apply).toList();
        nearby = nearby.map(apply).toList();
      }
    }
    return VolunteerData(me, missions, nearby, briefings, fetchedAt);
  }
}

class VolunteerRepo {
  static String _key(String id) => 'volunteer:$id';

  static VolunteerData? cached(String id) {
    final j = LocalDb.readJson(LocalDb.cache, _key(id));
    if (j == null) return null;
    try {
      return VolunteerData.fromJson(j);
    } catch (_) {
      return null; // saved by an older version of the app
    }
  }

  /// Loads from the server and saves a copy, including the full brief of every
  /// active mission, so nothing needs to be opened before losing signal.
  static Future<VolunteerData> refresh(String id) async {
    final r = await Future.wait([
      ApiService.getJson('/volunteers/$id'),
      ApiService.getJson('/volunteers/$id/missions'),
      ApiService.getJson('/volunteers/$id/nearby'),
    ]);
    final old = LocalDb.readJson(LocalDb.cache, _key(id))?['briefings'];
    final active = (r[1] as List)
        .where((m) => (m as Map)['status'] != 'resolved')
        .map((m) => (m as Map)['id'].toString());
    final briefings = <String, dynamic>{};
    await Future.wait(active.map((rid) async {
      try {
        briefings[rid] = await ApiService.getJson('/reports/$rid/briefing', slow: true);
      } catch (_) {
        if (old is Map && old[rid] != null) briefings[rid] = old[rid];
      }
    }));
    final j = {
      'me': r[0],
      'missions': r[1],
      'nearby': r[2],
      'briefings': briefings,
      'at': DateTime.now().toUtc().toIso8601String(),
    };
    await LocalDb.writeJson(LocalDb.cache, _key(id), j);
    return VolunteerData.fromJson(j);
  }
}
