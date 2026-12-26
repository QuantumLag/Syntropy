import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:syntropy/core/models/incident_model.dart';
import 'package:syntropy/core/services/local_db.dart';
import 'package:syntropy/core/services/session.dart';
import 'package:syntropy/core/services/sync_service.dart';

/// Thin client for the Syntropy FastAPI backend.
///
/// In the browser the app talks to whichever server it was loaded from. The Android
/// app uses the address it was built with (--dart-define=API_BASE=http://host:8000),
/// which can be changed on the sign-in screen.
class ApiService {
  static const String _built = String.fromEnvironment('API_BASE');

  static String get defaultServer {
    if (_built.isNotEmpty) return _built;
    if (!kIsWeb) return 'http://127.0.0.1:8000';
    // Port 5000 is the static dev server; the API is next to it on 8000.
    return Uri.base.port == 5000
        ? '${Uri.base.scheme}://${Uri.base.host}:8000'
        : Uri.base.origin;
  }

  static String get baseUrl => LocalDb.settings.get('server') ?? defaultServer;

  static Future<void> setServer(String address) async {
    var a = address.trim().replaceAll(RegExp(r'/+$'), '');
    if (a.isEmpty) return LocalDb.settings.delete('server');
    if (!a.startsWith('http')) a = 'http://$a';
    await LocalDb.settings.put('server', a);
  }

  /// Replaceable in tests.
  static http.Client client = http.Client();

  static const Duration _timeout = Duration(seconds: 15);
  static const Duration _aiTimeout = Duration(seconds: 120);
  // Generous: a photo over a 2G connection takes minutes.
  static const Duration _uploadTimeout = Duration(minutes: 10);

  static Uri _u(String path, [Map<String, String>? q]) =>
      Uri.parse('$baseUrl$path').replace(queryParameters: q);

  static Map<String, String> get _headers => {
        if (Session.instance.token != null) 'authorization': 'Bearer ${Session.instance.token}',
      };

  static dynamic _decode(http.Response r) {
    final body = utf8.decode(r.bodyBytes);
    if (r.statusCode >= 200 && r.statusCode < 300) {
      return body.isEmpty ? null : jsonDecode(body);
    }
    String message = 'The server returned an error (${r.statusCode}).';
    try {
      final j = jsonDecode(body);
      if (j is Map && j['detail'] is String) message = j['detail'] as String;
    } catch (_) {}
    throw ApiException(message, r.statusCode);
  }

  /// Runs a request and records whether the server could be reached.
  static Future<dynamic> _run(Future<http.Response> request, Duration timeout,
      {bool auth = true}) async {
    final token = Session.instance.token;
    final http.Response r;
    try {
      r = await request.timeout(timeout);
    } catch (_) {
      SyncService.instance.setOnline(false);
      throw OfflineException();
    }
    SyncService.instance.setOnline(true);
    try {
      return _decode(r);
    } on ApiException catch (e) {
      // A late reply to someone who has since signed out or switched says nothing about now.
      if (auth && e.isAuth && token == Session.instance.token) Session.instance.markExpired();
      rethrow;
    }
  }

  static Future<dynamic> getJson(String path, {Map<String, String>? query, bool slow = false}) =>
      _run(client.get(_u(path, query), headers: _headers), slow ? _aiTimeout : _timeout);

  static Future<Map<String, dynamic>> _postJson(String path, Map<String, dynamic> body,
      {bool auth = true, bool put = false}) async {
    final send = put ? client.put : client.post;
    final d = await _run(
        send(_u(path),
            headers: {..._headers, 'content-type': 'application/json'}, body: jsonEncode(body)),
        _timeout,
        auth: auth);
    return d is Map ? Map<String, dynamic>.from(d) : {};
  }

  static Future<dynamic> _upload(String path, List<int> bytes, String fileName,
      [Map<String, String> fields = const {}]) {
    final req = http.MultipartRequest('POST', _u(path))
      ..headers.addAll(_headers)
      ..fields.addAll(fields)
      ..files.add(http.MultipartFile.fromBytes('file', bytes, filename: fileName));
    return _run(client.send(req).then(http.Response.fromStream), _uploadTimeout);
  }

  static List<T> _list<T>(dynamic json, T Function(Map<String, dynamic>) f) =>
      (json as List).map((j) => f(Map<String, dynamic>.from(j as Map))).toList();

  // ── Sign-in & connection ──────────────────────────────────────────────
  static Future<void> login(String username, String password) async => Session.instance.signIn(
      await _postJson('/auth/login', {'username': username, 'password': password}, auth: false));

  /// Opens the sample data. A real session is kept aside and comes back afterwards.
  static Future<void> openDemo({bool volunteer = false}) async => Session.instance.signIn(
      await _postJson('/auth/demo', {'role': volunteer ? 'volunteer' : 'coordinator'}, auth: false));

  /// Creates the first admin on a new server.
  static Future<void> setUp(Map<String, String> fields) async =>
      Session.instance.signIn(await _postJson('/auth/setup', fields, auth: false));

  static Future<void> changePassword(String current, String next) async => Session.instance
      .signIn(await _postJson('/auth/password', {'current': current, 'new': next}));

  static Future<Map<String, dynamic>> health() async =>
      Map<String, dynamic>.from(await getJson('/health') as Map);

  static Future<Map<String, dynamic>> connectInfo() async =>
      Map<String, dynamic>.from(await getJson('/connect-info') as Map);

  // ── Coordinator ───────────────────────────────────────────────────────
  /// Loads the whole dashboard and keeps a copy for when the server is unreachable.
  static Future<DashboardData> fetchDashboard() async {
    final key = _dashboardKey;
    final r = await Future.wait([
      getJson('/reports'),
      getJson('/files/search', query: {'query': ''}),
      getJson('/volunteers'),
      getJson('/system'),
      getJson('/organisation'),
    ]);
    final j = {
      'reports': r[0],
      'files': r[1],
      'volunteers': r[2],
      'system': r[3],
      'organisation': r[4],
      'at': DateTime.now().toUtc().toIso8601String(),
    };
    await LocalDb.writeJson(LocalDb.cache, key, j);
    return DashboardData.fromJson(j);
  }

  static DashboardData? cachedDashboard() {
    final j = LocalDb.readJson(LocalDb.cache, _dashboardKey);
    if (j == null) return null;
    try {
      return DashboardData.fromJson(j);
    } catch (_) {
      return null; // saved by an older version of the app
    }
  }

  static String get _dashboardKey => 'dashboard:${Session.instance.workspace}';

  static Future<BriefingResult> fetchBriefing(String reportId, {bool refresh = false}) async =>
      BriefingResult.fromJson(Map<String, dynamic>.from(await getJson(
          '/reports/$reportId/briefing',
          query: refresh ? {'refresh': 'true'} : null,
          slow: true) as Map));

  static Future<void> deployTeam(String reportId, List<String> volunteerIds, {String? leadId}) =>
      _postJson('/reports/$reportId/deploy', {'volunteer_ids': volunteerIds, 'lead_id': leadId});

  static Future<void> setStatus(String reportId, String status) =>
      _postJson('/reports/$reportId/status', {'status': status});

  static Future<void> editIncident(String reportId, Map<String, dynamic> changes) =>
      _postJson('/reports/$reportId', changes, put: true);

  static Future<void> deleteIncident(String reportId) => _delete('/reports/$reportId');

  /// Runs the analysis again on the original file.
  static Future<void> analyseAgain(String reportId) => _run(
      client.post(_u('/reports/$reportId/analyse'), headers: _headers), _aiTimeout);

  static Future<void> setLocation(String reportId,
          {String? place, double? latitude, double? longitude}) =>
      _postJson('/reports/$reportId/location',
          {'location': place, 'latitude': latitude, 'longitude': longitude},
          put: true);

  // Volunteer accounts. Passwords are only ever returned by the call that creates them.
  static Future<Map<String, dynamic>> addVolunteer(Map<String, dynamic> body) =>
      _postJson('/volunteers', body);

  static Future<void> editVolunteer(String id, Map<String, dynamic> body) =>
      _postJson('/volunteers/$id', body, put: true);

  static Future<Map<String, dynamic>> resetVolunteerPassword(String id) =>
      _postJson('/volunteers/$id/password', {});

  static Future<void> removeVolunteer(String id) => _delete('/volunteers/$id');

  static Future<void> _delete(String path) =>
      _run(client.delete(_u(path), headers: _headers), _timeout);

  static Future<Map<String, dynamic>> importVolunteers(List<int> bytes, String name) async =>
      Map<String, dynamic>.from(await _upload('/volunteers/import', bytes, name) as Map);

  static String get volunteerTemplateUrl => '$baseUrl/volunteers/import-template.csv';

  // Administration
  static Future<List<Map<String, dynamic>>> staff() async => _list(await getJson('/staff'), (j) => j);

  static Future<Map<String, dynamic>> addStaff(String name, String username, bool admin) =>
      _postJson('/staff', {'name': name, 'username': username, 'admin': admin});

  static Future<void> setAdmin(String id, bool admin) =>
      _postJson('/staff/$id', {'admin': admin}, put: true);

  static Future<Map<String, dynamic>> resetStaffPassword(String id) =>
      _postJson('/staff/$id/password', {});

  static Future<void> removeStaff(String id) => _delete('/staff/$id');

  static Future<void> saveOrganisation(Map<String, dynamic> body) =>
      _postJson('/organisation', body, put: true);

  static Future<List<Map<String, dynamic>>> activity(int limit) async =>
      _list(await getJson('/activity', query: {'limit': '$limit'}), (j) => j);

  /// A short-lived link for "incidents.csv", "volunteers.csv" or "backup.zip".
  static Future<Uri> exportLink(String kind) async =>
      Uri.parse('$baseUrl${(await _postJson('/exports/$kind/link', {}))['url']}');

  static Future<void> resetDemo() => _postJson('/admin/reset-demo', {});

  static Future<Map<String, dynamic>> importBundle(List<int> bytes, String name) async =>
      Map<String, dynamic>.from(await _upload('/sync/bundle', bytes, name) as Map);

  static String downloadUrl(ReportFile f) =>
      (f.url != null && f.url!.startsWith('/')) ? '$baseUrl${f.url}' : (f.url ?? '');

  // ── Volunteer (called by SyncService, so failures are retried) ────────
  static Future<void> postMissionUpdate(String reportId,
          {required String volunteerId,
          required String status,
          String? note,
          String? clientId,
          DateTime? at}) =>
      _postJson('/reports/$reportId/updates', {
        'volunteer_id': volunteerId,
        'status': status,
        'note': note,
        'client_id': clientId,
        'at': at?.toUtc().toIso8601String(),
      });

  static Future<void> setAvailability(String volunteerId, bool available) =>
      _postJson('/volunteers/$volunteerId/availability', {'available': available});

  /// Uploads a raw field file and runs the full analysis on it.
  static Future<IncidentModel> processReport({
    required List<int> bytes,
    required String fileName,
    String location = '',
    String reportedBy = '',
    String notes = '',
    String clientId = '',
    DateTime? capturedAt,
    double? latitude,
    double? longitude,
  }) async =>
      incidentFromJson(Map<String, dynamic>.from(await _upload('/process', bytes, fileName, {
        'location': location,
        'reported_by': reportedBy,
        'notes': notes,
        'client_id': clientId,
        if (capturedAt != null) 'captured_at': capturedAt.toUtc().toIso8601String(),
        if (latitude != null) 'latitude': '$latitude',
        if (longitude != null) 'longitude': '$longitude',
      }) as Map));

  // ── JSON → model mapping ──────────────────────────────────────────────
  static UNCluster _cluster(String? raw) {
    switch ((raw ?? '').toLowerCase().replaceAll(RegExp(r'[^a-z]'), '')) {
      case 'wash':
        return UNCluster.wash;
      case 'protection':
        return UNCluster.protection;
      case 'education':
        return UNCluster.education;
      case 'foodsecurity':
      case 'food':
        return UNCluster.foodSecurity;
      case 'shelter':
        return UNCluster.shelter;
      case 'logistics':
        return UNCluster.logistics;
      default:
        return UNCluster.health;
    }
  }

  static String clusterName(UNCluster c) => switch (c) {
        UNCluster.wash => 'WASH',
        UNCluster.health => 'Health',
        UNCluster.protection => 'Protection',
        UNCluster.education => 'Education',
        UNCluster.foodSecurity => 'Food Security',
        UNCluster.shelter => 'Shelter',
        UNCluster.logistics => 'Logistics',
      };

  static PriorityLevel priorityFor(double score10) {
    if (score10 >= 8.5) return PriorityLevel.p1;
    if (score10 >= 7.0) return PriorityLevel.p2;
    if (score10 >= 5.0) return PriorityLevel.p3;
    if (score10 >= 3.0) return PriorityLevel.p4;
    return PriorityLevel.p5;
  }

  static String _phase(double mira) {
    if (mira >= 80) return 'Phase 3 · critical';
    if (mira >= 50) return 'Phase 2 · high';
    if (mira >= 35) return 'Phase 1 · moderate';
    return 'Phase 0 · low';
  }

  static IncidentStatus _status(String? s) {
    switch (s) {
      case 'deployed':
        return IncidentStatus.deployed;
      case 'resolved':
        return IncidentStatus.resolved;
      case 'processing':
        return IncidentStatus.processing;
      default:
        return IncidentStatus.active;
    }
  }

  static double? _numOrNull(dynamic v) => v is num ? v.toDouble() : null;

  static double _num(dynamic v, [double fallback = 0]) {
    if (v is num) return v.toDouble();
    return double.tryParse('${v ?? ''}') ?? fallback;
  }

  static const Map<UNCluster, String> _sphereStandard = {
    UNCluster.wash: 'Sphere WASH: at least 15 L of safe water per person per day.',
    UNCluster.health: 'Sphere Health: 1 community health worker per 1,000 people.',
    UNCluster.protection: 'Protection: safe environment for vulnerable groups.',
    UNCluster.education: 'INEE Education: 1 teacher per 40 children; safe space within 3 km.',
  };

  static IncidentModel incidentFromJson(Map<String, dynamic> j) {
    final id = (j['id'] ?? j['report_id'] ?? '').toString();
    final score10 = _num(j['priority_score']).clamp(0, 10).toDouble();
    final mira = score10 * 10;
    final bd = Map<String, dynamic>.from(j['priority_breakdown'] ?? {});
    final cluster = _cluster(j['un_cluster']);
    final gap = j['gap_analysis']?.toString();

    final briefing = j['briefing'];
    List<String> actions = [];
    if (briefing is Map && briefing['actions'] is List) {
      actions = (briefing['actions'] as List).map((e) => e.toString()).toList();
    }

    final description = [j['raw_transcription'], j['context']]
        .where((s) => s != null && s.toString().trim().isNotEmpty && s != 'Not clear')
        .map((s) => s.toString().trim())
        .firstWhere((_) => true, orElse: () => j['category']?.toString() ?? 'Field report');

    return IncidentModel(
      id: id.isEmpty ? 'INC-NEW' : 'INC-${id.substring(0, id.length < 6 ? id.length : 6).toUpperCase()}',
      reportId: id.isEmpty ? null : id,
      cluster: cluster,
      priority: priorityFor(score10),
      location: j['location'] == null || j['location'] == 'Not clear'
          ? 'Location not given'
          : j['location'].toString(),
      description: description,
      reportedAt: DateTime.tryParse(j['created_at']?.toString() ?? '')?.toLocal() ??
          DateTime.now(),
      status: _status(j['status']?.toString()),
      latitude: _numOrNull(j['latitude']),
      longitude: _numOrNull(j['longitude']),
      locationSource: j['location_source']?.toString(),
      locationMatch: j['location_match']?.toString(),
      locationPending: j['location_lookup'] == 'pending',
      miraScore: mira,
      severityScore: (_num(bd['severity']) * 4).clamp(0, 40).toDouble(),
      urgencyScore: (_num(bd['urgency']) * 4).clamp(0, 40).toDouble(),
      vulnerabilityScore: (_num(bd['vulnerability']) * 2).clamp(0, 20).toDouble(),
      miraPhase: _phase(mira),
      aiReasoning: (j['priority_reasoning'] ?? j['context'] ?? 'No reasoning available.')
          .toString(),
      strategicBriefing: actions,
      sphereChecks: [
        if (gap != null && gap.isNotEmpty)
          SphereCheck(
            standard: _sphereStandard[cluster] ?? '${cluster.label} minimum standard',
            isCompliant: false,
            gap: gap,
          ),
      ],
      reportedBy: (j['reported_by'] ?? j['context'] ?? 'Field report').toString(),
      aiMode: j['ai_mode']?.toString(),
      analysisPending: j['analysis_pending'] == true,
      outsideArea: j['outside_area'] == true,
      sourceFile: j['source_file']?.toString(),
      photoUrl: j['photo_url'] == null ? null : '$baseUrl${j['photo_url']}',
      gapAnalysis: gap,
      certainty: j['certainty'] == null ? null : _num(j['certainty']),
      missionUpdates: ((j['mission_updates'] as List?) ?? [])
          .map((u) => Map<String, dynamic>.from(u))
          .map((u) => MissionUpdate(
                volunteerId: (u['volunteer_id'] ?? '').toString(),
                volunteerName: (u['volunteer_name'] ?? 'Volunteer').toString(),
                status: (u['status'] ?? 'note').toString(),
                note: u['note']?.toString(),
                at: DateTime.tryParse(u['at']?.toString() ?? '')?.toLocal() ?? DateTime.now(),
                clientId: u['client_id']?.toString(),
              ))
          .toList(),
      deployedTeam:
          ((j['deployed_team'] as List?) ?? []).map((e) => e.toString()).toList(),
    );
  }

  static VolunteerModel volunteerFromJson(Map<String, dynamic> j) {
    final name = (j['name'] ?? 'Volunteer').toString();
    final parts = name
        .replaceAll(RegExp(r'^(Dr|Mr|Ms|Mrs)\.?\s+'), '')
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    final initials = parts.isEmpty
        ? '?'
        : (parts.first[0] + (parts.length > 1 ? parts.last[0] : '')).toUpperCase();
    final specialty = (j['specialty'] ?? '').toString();
    final active = _num(j['active_missions']).toInt();
    final exp = (j['experience_level'] ?? '').toString();
    return VolunteerModel(
      id: (j['id'] ?? name).toString(),
      name: name,
      initials: initials,
      skills: [
        ...specialty
            .split(RegExp(r'\s*[/&,]\s*'))
            .where((s) => s.trim().isNotEmpty)
            .map((s) => s.trim()),
        if (exp.isNotEmpty) exp,
      ],
      latitude: _numOrNull(j['latitude']),
      longitude: _numOrNull(j['longitude']),
      distanceKm: _numOrNull(j['distance_km']),
      locationMatch: j['location_match']?.toString(),
      locationPending: j['location_lookup'] == 'pending',
      isAvailable: (j['status'] ?? 'available') == 'available' && active <= 2,
      activeDeployments: active.clamp(0, 3),
      isLead: j['team_role'] == 'Lead',
      specialty: specialty,
      experienceLevel: exp,
      username: j['username']?.toString(),
      area: j['location']?.toString(),
      assets: ((j['available_assets'] as List?) ?? []).map((e) => e.toString()).toList(),
      status: (j['status'] ?? 'available').toString(),
      missionsCompleted: _num(j['missions_completed']).toInt(),
      phone: j['phone']?.toString(),
      languages: ((j['languages'] as List?) ?? []).map((e) => e.toString()).toList(),
    );
  }

  static ReportFile fileFromJson(Map<String, dynamic> j) {
    final type = (j['fileType'] ?? 'other').toString();
    final linked = j['linkedReportId']?.toString();
    return ReportFile(
      id: (j['id'] ?? '').toString(),
      name: (j['fileName'] ?? 'file').toString(),
      fileType: type == 'other' ? 'form' : type,
      uploadedAt:
          DateTime.tryParse(j['timestamp']?.toString() ?? '')?.toLocal() ?? DateTime.now(),
      isProcessing: false,
      reportId: linked,
      linkedIncidentId: linked == null
          ? null
          : 'INC-${linked.substring(0, linked.length < 6 ? linked.length : 6).toUpperCase()}',
      url: j['url']?.toString(),
      sizeBytes: j['size'] is num ? (j['size'] as num).toInt() : null,
    );
  }
}

/// The server answered, and said no.
class ApiException implements Exception {
  final String message;
  final int statusCode;
  ApiException(this.message, [this.statusCode = 0]);

  bool get isAuth => statusCode == 401;

  /// Sending the same thing again won't help.
  bool get isPermanent =>
      statusCode >= 400 && statusCode < 500 && !isAuth && !const [408, 425, 429].contains(statusCode);

  @override
  String toString() => message;
}

/// The server couldn't be reached at all.
class OfflineException implements Exception {
  @override
  String toString() => "Can't reach the server.";
}

class DashboardData {
  final List<IncidentModel> incidents;
  final List<ReportFile> files;
  final List<VolunteerModel> volunteers;
  final Map<String, dynamic> system;
  final Map<String, dynamic> organisation;
  final DateTime fetchedAt;

  DashboardData(this.incidents, this.files, this.volunteers, this.system, this.organisation, this.fetchedAt);

  factory DashboardData.fromJson(Map<String, dynamic> j) => DashboardData(
        ApiService._list(j['reports'], ApiService.incidentFromJson),
        ApiService._list(j['files'], ApiService.fileFromJson),
        ApiService._list(j['volunteers'], ApiService.volunteerFromJson),
        Map<String, dynamic>.from(j['system'] as Map),
        Map<String, dynamic>.from(j['organisation'] as Map),
        DateTime.parse(j['at'] as String).toLocal(),
      );
}

class BriefingResult {
  final List<String> actions;
  final String resourceGaps;
  final String deploymentStrategy;
  final String source;
  final List<VolunteerModel> team;
  final double? latitude;
  final double? longitude;

  BriefingResult({
    required this.actions,
    required this.resourceGaps,
    required this.deploymentStrategy,
    required this.source,
    required this.team,
    this.latitude,
    this.longitude,
  });

  factory BriefingResult.fromJson(Map<String, dynamic> j) {
    final b = Map<String, dynamic>.from(j['briefing'] ?? {});
    final inc = Map<String, dynamic>.from(j['incident'] ?? {});
    return BriefingResult(
      actions: ((b['actions'] as List?) ?? []).map((e) => e.toString()).toList(),
      resourceGaps: (b['resource_gaps'] ?? '').toString(),
      deploymentStrategy: (b['deployment_strategy'] ?? j['strategy_text'] ?? '').toString(),
      source: (b['source'] ?? '').toString(),
      team: ((j['matched_volunteers'] as List?) ?? [])
          .map((v) => ApiService.volunteerFromJson(Map<String, dynamic>.from(v)))
          .toList(),
      latitude: (inc['latitude'] as num?)?.toDouble(),
      longitude: (inc['longitude'] as num?)?.toDouble(),
    );
  }
}

/// An incident as seen from a volunteer: their role, latest status and distance.
class VolunteerMission {
  final IncidentModel incident;
  final String role; // Lead | Support
  final String myStatus; // assigned | en_route | on_site | completed
  final double? distanceKm;
  final bool skillMatch;
  final bool iOffered;

  VolunteerMission({
    required this.incident,
    required this.role,
    required this.myStatus,
    this.distanceKm,
    this.skillMatch = false,
    this.iOffered = false,
  });

  factory VolunteerMission.fromJson(Map<String, dynamic> j) => VolunteerMission(
        incident: ApiService.incidentFromJson(j),
        role: (j['my_role'] ?? 'Support').toString(),
        myStatus: (j['my_status'] ?? 'assigned').toString(),
        distanceKm: (j['distance_km'] as num?)?.toDouble(),
        skillMatch: j['skill_match'] == true,
        iOffered: j['i_offered'] == true,
      );

  static const _steps = ['assigned', 'en_route', 'on_site', 'completed'];
  int get step => _steps.indexOf(myStatus).clamp(0, 3);
  bool get isActive => incident.status != IncidentStatus.resolved && myStatus != 'completed';

  VolunteerMission withUpdate(MissionUpdate u) {
    final known = incident.missionUpdates.any((x) => x.clientId != null && x.clientId == u.clientId);
    if (known) return this;
    return VolunteerMission(
      incident: incident.withUpdate(u),
      role: role,
      myStatus: _steps.contains(u.status) ? u.status : myStatus,
      distanceKm: distanceKm,
      skillMatch: skillMatch,
      iOffered: iOffered || u.status == 'offered',
    );
  }
}
