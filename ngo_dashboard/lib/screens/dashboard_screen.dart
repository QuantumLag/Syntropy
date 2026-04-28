import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:http/http.dart' as http;

import '../models/incident.dart';
import '../models/volunteer.dart';
import '../theme/app_theme.dart';
import '../widgets/incident_card.dart';
import '../widgets/detail_view.dart';
import '../widgets/map_view.dart';
import 'file_explorer_screen.dart';
import 'package:file_picker/file_picker.dart' as fp;

class DashboardScreen extends StatefulWidget {
  final bool isDemoMode;
  const DashboardScreen({super.key, this.isDemoMode = false});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  int _selectedIndex = 0;
  Map<String, dynamic>? selectedReport;
  String? selectedId;
  late bool _useDemo;
  StrategicMatchResult? _latestMatch;

  static const String _backendBase = 'http://127.0.0.1:8000';

  @override
  void initState() {
    super.initState();
    _useDemo = widget.isDemoMode;
  }

  // ── Demo / Mock Data — enriched with all RAG fields ──────────────────────
  final List<Map<String, dynamic>> _sampleReports = [
    {
      'id': 'demo-1',
      // Legacy field kept for backward compat
      'category': 'Emergency Medical',
      // RAG-derived UN cluster
      'un_cluster': 'Health',
      'priority_score': 9.1,
      'location': 'Sector 14, Downtown',
      'status': 'pending_review',
      'raw_transcription':
          'Severe accident reported near the junction. Multiple casualties likely. '
          'Needs immediate ambulance and trauma kits.',
      'priority_reasoning':
          'High priority due to confirmed casualties, immediate life-threatening need, '
          'and insufficient local medical infrastructure.',
      'gap_analysis':
          'Critical shortage of trauma care personnel; no advanced life support '
          'units deployed within a 10 km radius.',
      'priority_breakdown': {
        'severity': 9.5,
        'urgency': 9.2,
        'vulnerability': 8.6,
      },
      'field_observations': {'casualties': '3+', 'severity': 'Critical'},
      'context': 'Reported via emergency citizen hotline.',
      'latitude': 12.9758,
      'longitude': 77.6031,
    },
    {
      'id': 'demo-2',
      'category': 'Infrastructure',
      'un_cluster': 'WASH',
      'priority_score': 6.4,
      'location': 'Wazirpur Bridge',
      'status': 'pending_review',
      'raw_transcription':
          'Cracks visible on the bridge support. Traffic jam building up. '
          'No clean water access downstream due to pipe rupture.',
      'priority_reasoning':
          'Moderate priority. Infrastructure risk requires engineering assessment; '
          'water contamination risk elevates urgency.',
      'gap_analysis':
          'No water-quality testing kits available on-site; downstream communities '
          'lack alternative clean-water sources.',
      'priority_breakdown': {
        'severity': 6.8,
        'urgency': 6.5,
        'vulnerability': 5.9,
      },
      'field_observations': {'traffic_impact': 'High', 'risk': 'Structural'},
      'context': 'Validated by local traffic monitor.',
      'latitude': 12.9801,
      'longitude': 77.5763,
    },
    {
      'id': 'demo-3',
      'category': 'Utility Failure',
      'un_cluster': 'Protection',
      'priority_score': 3.5,
      'location': 'Old Town Square',
      'status': 'resolved',
      'raw_transcription':
          'Water main burst. Street flooded. Elderly residents evacuated to community hall.',
      'priority_reasoning':
          'Low urgency — no life-threatening injuries; property damage contained.',
      'gap_analysis':
          'Elderly evacuees lack access to prescription medications left in flooded homes.',
      'priority_breakdown': {
        'severity': 3.2,
        'urgency': 3.8,
        'vulnerability': 4.5,
      },
      'field_observations': {'service': 'Water', 'area': 'Commercial'},
      'context': 'Maintenance team notified.',
      'latitude': 12.9578,
      'longitude': 77.5894,
    },
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      floatingActionButton: _selectedIndex == 0 ? FloatingActionButton.extended(
        onPressed: _uploadFiles,
        icon: const Icon(Icons.cloud_upload),
        label: const Text('New Upload'),
        backgroundColor: AppTheme.accent,
      ) : null,
      body: Row(
        children: [
          // ── Navigation Rail ───────────────────────────────────────────────
          NavigationRail(
            backgroundColor: AppTheme.surface,
            selectedIndex: _selectedIndex,
            onDestinationSelected: (int index) {
              setState(() {
                _selectedIndex = index;
              });
            },
            selectedIconTheme: const IconThemeData(color: AppTheme.accent),
            unselectedIconTheme: IconThemeData(color: AppTheme.textSecondary.withValues(alpha: 0.5)),
            selectedLabelTextStyle: const TextStyle(color: AppTheme.accent),
            unselectedLabelTextStyle: TextStyle(color: AppTheme.textSecondary.withValues(alpha: 0.5)),
            destinations: const [
              NavigationRailDestination(
                icon: Icon(Icons.dashboard_outlined),
                selectedIcon: Icon(Icons.dashboard),
                label: Text('Dashboard'),
              ),
              NavigationRailDestination(
                icon: Icon(Icons.folder_outlined),
                selectedIcon: Icon(Icons.folder),
                label: Text('Vault'),
              ),
            ],
          ),
          const VerticalDivider(thickness: 1, width: 1, color: AppTheme.border),
          // ── Main Content ──────────────────────────────────────────────────
          Expanded(
            child: _selectedIndex == 0 ? _buildDashboardBody() : FileExplorerScreen(isDemoMode: _useDemo),
          ),
        ],
      ),
    );
  }

  Future<void> _uploadFiles() async {
    try {
      final result = await fp.FilePicker.platform.pickFiles(allowMultiple: true);
      if (result == null || result.files.isEmpty) return;

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Uploading files...')));

      for (var file in result.files) {
        if (file.bytes != null) {
          final fileName = file.name;
          final fileType = fileName.split('.').last.toLowerCase();
          
          // 1. Immediate Firestore entry (for reactive UI)
          await FirebaseFirestore.instance.collection('raw_files').add({
            'fileName': fileName,
            'fileType': fileType,
            'uploadedBy': 'admin',
            'timestamp': FieldValue.serverTimestamp(),
            'isProcessed': false,
            'url': '', // Will be filled by backend
          });

          // 2. Upload to Vault Storage & Trigger Pipeline
          var request = http.MultipartRequest('POST', Uri.parse('$_backendBase/files/upload'));
          request.files.add(http.MultipartFile.fromBytes('file', file.bytes!, filename: fileName));
          request.fields['uploaded_by'] = 'admin';
          var response = await request.send();

          if (response.statusCode == 200) {
            var processReq = http.MultipartRequest('POST', Uri.parse('$_backendBase/process'));
            processReq.files.add(http.MultipartFile.fromBytes('file', file.bytes!, filename: fileName));
            await processReq.send();
          }
        }
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Upload & Processing complete!')));
    } catch (e) {
      debugPrint('Upload error: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Upload failed: $e')));
    }
  }

  Widget _buildDashboardBody() {
    final bool isPanelOpen = selectedReport != null;
    final double screenWidth = MediaQuery.of(context).size.width;
    // Side pane takes 35% of the total dashboard area (excluding nav rail)
    final double panelWidth = (screenWidth - 80) * 0.35; 

    return Row(
      children: [
        // ── Left Pane: Sidebar (Incidents List) ──────────────────────────
        Container(
          width: 380,
          decoration: const BoxDecoration(
            color: AppTheme.surface,
            border: Border(right: BorderSide(color: AppTheme.border, width: 1)),
          ),
          child: Column(
            children: [
              _buildSidebarHeader(),
              Expanded(
                child: _useDemo ? _buildDemoList() : _buildFirestoreList(),
              ),
            ],
          ),
        ),

        // ── Main Viewport: Map + Sliding Detail Pane ─────────────────────
        Expanded(
          child: Stack(
            children: [
              // 1. The Map (Background)
              Positioned.fill(
                child: MapView(
                  incident: selectedReport == null ? null : Incident.fromMap(selectedReport!),
                  matchedVolunteers: _latestMatch?.volunteers ?? const <Volunteer>[],
                  onMarkerTapped: (incident) {
                    setState(() {
                      selectedId = incident.id;
                      selectedReport = incident.toMap();
                      _latestMatch = null;
                    });
                  },
                ),
              ),

              // 2. The Sliding Side Pane (Detail View)
              AnimatedPositioned(
                duration: const Duration(milliseconds: 400),
                curve: Curves.easeInOutCubic,
                right: isPanelOpen ? 0 : -panelWidth,
                top: 0,
                bottom: 0,
                width: panelWidth,
                child: Container(
                  decoration: BoxDecoration(
                    color: AppTheme.background.withValues(alpha: 0.85),
                    border: const Border(left: BorderSide(color: AppTheme.border, width: 1)),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.3),
                        blurRadius: 20,
                        spreadRadius: 5,
                      ),
                    ],
                  ),
                  child: DetailView(
                    report: selectedReport,
                    strategicMatch: _latestMatch,
                    onMatchRequested: _runStrategicMatch,
                    onClose: () => setState(() {
                      selectedReport = null;
                      selectedId = null;
                      _latestMatch = null;
                    }),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ── Sidebar Header ─────────────────────────────────────────────────────────
  Widget _buildSidebarHeader() {
    return Container(
      padding: const EdgeInsets.fromLTRB(24, 60, 24, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppTheme.accent.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.shield_rounded,
                    color: AppTheme.accent, size: 28),
              ),
              const SizedBox(width: 16),
              const Text(
                'SYNTROPY',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -1,
                  color: AppTheme.textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'INCIDENTS',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 2,
                  color: AppTheme.textSecondary.withValues(alpha: 0.8),
                ),
              ),
              _buildStatusBadge(),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatusBadge() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: (_useDemo ? AppTheme.warning : AppTheme.stable)
            .withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: (_useDemo ? AppTheme.warning : AppTheme.stable)
              .withValues(alpha: 0.3),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircleAvatar(
              radius: 3,
              backgroundColor:
                  _useDemo ? AppTheme.warning : AppTheme.stable),
          const SizedBox(width: 6),
          Text(
            _useDemo ? 'DEMO MODE' : 'LIVE FEED',
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.bold,
              color: _useDemo ? AppTheme.warning : AppTheme.stable,
            ),
          ),
        ],
      ),
    );
  }

  // ── Demo List ──────────────────────────────────────────────────────────────
  Widget _buildDemoList() {
    final top5 = _sampleReports.take(5).toList();
    final rest = _sampleReports.skip(5).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildHighUrgencyCarouselDemo(top5),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('ALL REPORTS', style: TextStyle(color: AppTheme.textSecondary, fontSize: 12, fontWeight: FontWeight.bold, letterSpacing: 1.2)),
              TextButton(onPressed: () {}, child: const Text('View All', style: TextStyle(color: AppTheme.accent))),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(vertical: 8),
            itemCount: rest.length,
            itemBuilder: (context, index) {
              final data = rest[index];
              final id = data['id'] as String;

              return IncidentCard(
                report: data,
                isSelected: selectedId == id,
                onTap: () => setState(() {
                  selectedId = id;
                  selectedReport = data;
                  _latestMatch = null;
                }),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildHighUrgencyCarouselDemo(List<Map<String, dynamic>> docs) {
    return SizedBox(
      height: 180,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: docs.length,
        itemBuilder: (context, index) {
          final data = docs[index];
          final id = data['id'] as String;
          return SizedBox(
            width: 320,
            child: IncidentCard(
              report: data,
              isSelected: selectedId == id,
              onTap: () => setState(() {
                selectedId = id;
                selectedReport = data;
                _latestMatch = null;
              }),
            ),
          );
        },
      ),
    );
  }

  // ── Live Firestore List ────────────────────────────────────────────────────
  Widget _buildFirestoreList() {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('reports')
          .orderBy('priority_score', descending: true)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _buildErrorState(snapshot.error.toString());
        }

        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
              child: CircularProgressIndicator(color: AppTheme.accent));
        }

        final docs = snapshot.data?.docs ?? [];

        if (docs.isEmpty) {
          return _buildEmptyState();
        }

        final top5 = docs.take(5).toList();
        final rest = docs.skip(5).toList();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildHighUrgencyCarouselFirestore(top5),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('ALL REPORTS', style: TextStyle(color: AppTheme.textSecondary, fontSize: 12, fontWeight: FontWeight.bold, letterSpacing: 1.2)),
                  TextButton(onPressed: () {}, child: const Text('View All', style: TextStyle(color: AppTheme.accent))),
                ],
              ),
            ),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(vertical: 8),
                itemCount: rest.length,
                itemBuilder: (context, index) {
                  final doc = rest[index];
                  final raw = doc.data() as Map<String, dynamic>;
                  final data = _normaliseFirestoreDoc(doc.id, raw);

                  return IncidentCard(
                    report: data,
                    isSelected: selectedId == doc.id,
                    onTap: () => setState(() {
                      selectedId = doc.id;
                      selectedReport = data;
                      _latestMatch = null;
                    }),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildHighUrgencyCarouselFirestore(List<QueryDocumentSnapshot> docs) {
    return SizedBox(
      height: 180,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: docs.length,
        itemBuilder: (context, index) {
          final doc = docs[index];
          final raw = doc.data() as Map<String, dynamic>;
          final data = _normaliseFirestoreDoc(doc.id, raw);
          
          return SizedBox(
            width: 320,
            child: IncidentCard(
              report: data,
              isSelected: selectedId == doc.id,
              onTap: () => setState(() {
                selectedId = doc.id;
                selectedReport = data;
                _latestMatch = null;
              }),
            ),
          );
        },
      ),
    );
  }

  /// Normalises a raw Firestore document into a clean, typed Map.
  /// Any field emitted by the Python RAG backend is forwarded as-is so that
  /// the widgets always receive fresh data the instant the backend writes it.
  Map<String, dynamic> _normaliseFirestoreDoc(
      String id, Map<String, dynamic> raw) {
    final coords = _mockCoordinatesFor(id);

    double asDouble(dynamic value, double fallback) {
      if (value is num) {
        return value.toDouble();
      }
      return fallback;
    }

    // priority_breakdown may arrive as a nested Firestore map — convert safely.
    Map<String, double> breakdown = {};
    final rawBreakdown = raw['priority_breakdown'];
    if (rawBreakdown is Map) {
      rawBreakdown.forEach((k, v) {
        if (v != null) {
          breakdown[k.toString()] = (v as num).toDouble();
        }
      });
    }

    return {
      // Core identity
      'id': id,

      // Legacy field (kept for backward compatibility)
      'category': raw['category'] ?? 'General',

      // ── New RAG fields ────────────────────────────────────────────────────
      'un_cluster': raw['un_cluster'] ?? raw['category'] ?? 'General',
      'gap_analysis': raw['gap_analysis'] ?? '',
      'priority_breakdown': breakdown,

      // ── Scalar scores ─────────────────────────────────────────────────────
      'priority_score': (raw['priority_score'] ?? 5).toDouble(),

      // ── Descriptive text fields ───────────────────────────────────────────
      'location': raw['location'] ?? 'Unknown Location',
      'status': raw['status'] ?? 'pending_review',
      'raw_transcription': raw['raw_transcription'] ?? '',
      'priority_reasoning': raw['priority_reasoning'] ?? '',
      'context': raw['context'] ?? '',
      'latitude': asDouble(raw['latitude'], coords.$1),
      'longitude': asDouble(raw['longitude'], coords.$2),

      // ── Nested map ────────────────────────────────────────────────────────
      'field_observations':
          Map<String, dynamic>.from(raw['field_observations'] ?? {}),
    };
  }

  (double, double) _mockCoordinatesFor(String seed) {
    final hash = seed.codeUnits.fold<int>(0, (acc, c) => acc + c);
    final lat = 12.9716 + ((hash % 140) - 70) / 1000.0;
    final lng = 77.5946 + (((hash ~/ 7) % 140) - 70) / 1000.0;
    return (lat, lng);
  }

  Future<StrategicMatchResult?> _runStrategicMatch(Map<String, dynamic> report) async {
    final reportId = (report['id'] ?? '').toString();
    if (reportId.isEmpty) return null;

    StrategicMatchResult? result;

    if (_useDemo || reportId.startsWith('demo-')) {
      // Hardcoded demo strategy for demo mode
      result = StrategicMatchResult(
        strategyText: "DEMO STRATEGY: Deploying emergency medical team to ${report['location']}. "
            "Coordinating with local UN cluster leads. Establishing a temporary triage center "
            "to manage casualties and stabilize the area. Estimated response time: 15 mins.",
        volunteers: [
          Volunteer(
            name: 'John Doe',
            latitude: (report['latitude'] ?? 12.9758) + 0.002,
            longitude: (report['longitude'] ?? 77.6031) + 0.002,
            distanceKm: 0.8,
            specialty: 'Trauma Surgeon',
            teamRole: 'Lead',
            location: 'Downtown Base',
            experienceLevel: 'Expert',
            availableAssets: ['First Aid Kit', 'Trauma Pack'],
          ),
          Volunteer(
            name: 'Jane Smith',
            latitude: (report['latitude'] ?? 12.9758) - 0.002,
            longitude: (report['longitude'] ?? 77.6031) + 0.001,
            distanceKm: 1.2,
            specialty: 'Paramedic',
            teamRole: 'Support',
            location: 'East Wing',
            experienceLevel: 'Senior',
            availableAssets: ['Oxygen Tank'],
          ),
          Volunteer(
            name: 'Mike Ross',
            latitude: (report['latitude'] ?? 12.9758) + 0.001,
            longitude: (report['longitude'] ?? 77.6031) - 0.003,
            distanceKm: 2.1,
            specialty: 'Logistics',
            teamRole: 'Support',
            location: 'Supply Depot',
            experienceLevel: 'Intermediate',
            availableAssets: ['Truck'],
          ),
        ],
      );
    } else {
      try {
        final uri = Uri.parse('$_backendBase/reports/$reportId/briefing');
        final response = await http.get(uri);
        if (response.statusCode >= 200 && response.statusCode < 300) {
          final Map<String, dynamic> body = jsonDecode(response.body) as Map<String, dynamic>;
          final strategy = (body['strategy_text'] ?? '').toString();
          final volunteersRaw = (body['matched_volunteers'] as List<dynamic>? ?? const <dynamic>[])
              .cast<Map<String, dynamic>>();
          final volunteers = volunteersRaw.map(Volunteer.fromMap).toList(growable: false);

          final incidentRaw = (body['incident'] as Map<String, dynamic>? ?? const <String, dynamic>{});
          if (incidentRaw.isNotEmpty && selectedReport != null && selectedId == reportId) {
            setState(() {
              selectedReport = {
                ...selectedReport!,
                'latitude': (incidentRaw['latitude'] ?? selectedReport!['latitude']),
                'longitude': (incidentRaw['longitude'] ?? selectedReport!['longitude']),
                'gap_analysis': (incidentRaw['gap_analysis'] ?? selectedReport!['gap_analysis']),
              };
            });
          }
          result = StrategicMatchResult(strategyText: strategy, volunteers: volunteers);
        }
      } catch (e) {
        debugPrint('Backend match failed, falling back to demo: $e');
      }

      // Fallback if backend fails
      result ??= StrategicMatchResult(
        strategyText: "FALLBACK STRATEGY: Unable to reach backend. Assessing local resources. "
            "Standard protocol initiated for ${report['un_cluster']}. Please check network connectivity.",
        volunteers: [],
      );
    }

    if (!mounted) return result;

    setState(() {
      _latestMatch = result;
    });

    return result;
  }

  // ── Empty / Error States ───────────────────────────────────────────────────
  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.inbox_outlined,
              size: 48, color: AppTheme.textSecondary),
          const SizedBox(height: 16),
          const Text(
            'No live reports yet.',
            style: TextStyle(color: AppTheme.textSecondary),
          ),
          const SizedBox(height: 24),
          TextButton.icon(
            onPressed: () => setState(() => _useDemo = true),
            icon: const Icon(Icons.play_circle_outline),
            label: const Text('Launch Demo Data'),
            style:
                TextButton.styleFrom(foregroundColor: AppTheme.accent),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorState(String error) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline,
                size: 48, color: AppTheme.urgent),
            const SizedBox(height: 16),
            Text(
              'Connection Error',
              style: TextStyle(
                  color: AppTheme.urgent, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            const Text(
              'Unable to reach Firebase. This is expected if web '
              'configuration is missing.',
              textAlign: TextAlign.center,
              style: TextStyle(
                  color: AppTheme.textSecondary, fontSize: 12),
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: () => setState(() => _useDemo = true),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.surfaceElevated,
                foregroundColor: AppTheme.textPrimary,
              ),
              child: const Text('Switch to Demo Mode'),
            ),
          ],
        ),
      ),
    );
  }
}
