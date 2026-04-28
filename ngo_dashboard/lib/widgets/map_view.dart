import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../models/incident.dart';
import '../models/volunteer.dart';
import '../theme/app_theme.dart';

class MapView extends StatefulWidget {
  final Incident? incident;
  final List<Volunteer> matchedVolunteers;
  final Function(Incident)? onMarkerTapped;

  const MapView({
    super.key,
    required this.incident,
    required this.matchedVolunteers,
    this.onMarkerTapped,
  });

  @override
  State<MapView> createState() => _MapViewState();
}

class _MapViewState extends State<MapView> {
  GoogleMapController? _controller;
  late final Stream<int> _pulseStream;

  static const CameraPosition _defaultCamera = CameraPosition(
    target: LatLng(12.9716, 77.5946),
    zoom: 11.8,
  );

  @override
  void initState() {
    super.initState();
    _pulseStream = Stream<int>.periodic(const Duration(milliseconds: 140), (i) => i);
  }

  @override
  void didUpdateWidget(covariant MapView oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldKey = _matchKey(oldWidget.incident, oldWidget.matchedVolunteers);
    final newKey = _matchKey(widget.incident, widget.matchedVolunteers);
    if (oldKey != newKey) {
      unawaited(_flyToMatchArea());
    }
  }

  String _matchKey(Incident? incident, List<Volunteer> volunteers) {
    final volunteerNames = volunteers.map((v) => v.name).join('|');
    return '${incident?.id ?? 'none'}|$volunteerNames';
  }

  Future<void> _flyToMatchArea() async {
    if (_controller == null || widget.incident == null) return;

    final incident = widget.incident!;
    final points = <LatLng>[
      LatLng(incident.latitude, incident.longitude),
      ...widget.matchedVolunteers.map((v) => LatLng(v.latitude, v.longitude)),
    ];

    if (points.length == 1) {
      await _controller!.animateCamera(
        CameraUpdate.newCameraPosition(
          CameraPosition(target: points.first, zoom: 13.5),
        ),
      );
      return;
    }

    final lats = points.map((p) => p.latitude).toList();
    final lngs = points.map((p) => p.longitude).toList();

    final bounds = LatLngBounds(
      southwest: LatLng(lats.reduce(math.min), lngs.reduce(math.min)),
      northeast: LatLng(lats.reduce(math.max), lngs.reduce(math.max)),
    );

    await _controller!.animateCamera(CameraUpdate.newLatLngBounds(bounds, 110));
  }

  double _pulseRadiusMeters(int tick, Incident incident) {
    final base = incident.priorityScore >= 8
        ? 300.0
        : (incident.priorityScore >= 5 ? 230.0 : 170.0);
    // Pulse speed = priority intensity (higher score = faster pulse)
    final double speedFactor = math.max(0.5, 11 - incident.priorityScore);
    final oscillation = 120 * (1 + math.sin(tick / speedFactor));
    return base + oscillation;
  }

  Color _incidentPulseColor(Incident incident) {
    if (incident.priorityScore >= 8) return AppTheme.urgent;
    if (incident.priorityScore >= 5) return AppTheme.warning;
    return AppTheme.stable;
  }

  BitmapDescriptor _incidentMarkerIcon(Incident incident) {
    final cluster = incident.unCluster.toLowerCase();
    if (cluster.contains('wash')) {
      return BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueAzure);
    }
    if (cluster.contains('health')) {
      return BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueRed);
    }
    return BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueViolet);
  }

  Set<Marker> _buildMarkers() {
    if (widget.incident == null) return <Marker>{};
    final incident = widget.incident!;

    final markers = <Marker>{
      Marker(
        markerId: const MarkerId('incident'),
        position: LatLng(incident.latitude, incident.longitude),
        icon: _incidentMarkerIcon(incident),
        onTap: () {
          if (widget.onMarkerTapped != null) {
            widget.onMarkerTapped!(incident);
          } else {
            _showMiniBrief(incident);
          }
        },
        zIndexInt: 3,
      ),
    };

    for (final v in widget.matchedVolunteers) {
      markers.add(
        Marker(
          markerId: MarkerId('vol-${v.name}'),
          position: LatLng(v.latitude, v.longitude),
          icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueCyan),
          infoWindow: InfoWindow(
            title: '${v.name} (${v.teamRole})',
            snippet: '${v.specialty} • ${v.distanceKm.toStringAsFixed(1)} km',
          ),
          zIndexInt: 2,
        ),
      );
    }

    return markers;
  }

  void _showMiniBrief(Incident incident) {
    int phase = 1;
    if (incident.priorityScore >= 8) {
      phase = 5;
    } else if (incident.priorityScore >= 6) {
      phase = 4;
    } else if (incident.priorityScore >= 4) {
      phase = 3;
    } else if (incident.priorityScore >= 2) {
      phase = 2;
    }

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        padding: const EdgeInsets.all(24),
        decoration: const BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.warning_amber_rounded, color: AppTheme.accent, size: 32),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(incident.unCluster.toUpperCase(), style: const TextStyle(color: AppTheme.textSecondary, fontWeight: FontWeight.bold)),
                      Text('Phase $phase Emergency', style: const TextStyle(color: AppTheme.textPrimary, fontSize: 18, fontWeight: FontWeight.bold)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            const Center(child: Icon(Icons.satellite_alt, size: 64, color: AppTheme.border)), // Placeholder for image
            const SizedBox(height: 16),
            Text(incident.location, style: const TextStyle(color: AppTheme.textSecondary)),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: AppTheme.surfaceElevated),
                onPressed: () => Navigator.pop(context),
                child: const Text('Close Mini-Brief', style: TextStyle(color: AppTheme.textPrimary)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Set<Polyline> _buildPolylines() {
    if (widget.incident == null || widget.matchedVolunteers.isEmpty) return <Polyline>{};
    final incident = widget.incident!;
    final polylines = <Polyline>{};

    for (var entry in widget.matchedVolunteers.asMap().entries) {
      final idx = entry.key;
      final v = entry.value;
      final pts = [
        LatLng(incident.latitude, incident.longitude),
        LatLng(v.latitude, v.longitude),
      ];
      // Glow
      polylines.add(Polyline(
        polylineId: PolylineId('glow-$idx'),
        points: pts,
        color: AppTheme.accent.withValues(alpha: 0.2),
        width: 8,
      ));
      // Dash
      polylines.add(Polyline(
        polylineId: PolylineId('spider-$idx'),
        points: pts,
        color: AppTheme.accent,
        width: 3,
        patterns: [PatternItem.dash(18), PatternItem.gap(12)],
      ));
    }
    return polylines;
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: Stack(
        children: [
          StreamBuilder<int>(
            stream: _pulseStream,
            builder: (context, snapshot) {
              final tick = snapshot.data ?? 0;
              final circles = <Circle>{};

              if (widget.incident != null) {
                final incident = widget.incident!;
                final pulseColor = _incidentPulseColor(incident);
                circles.add(
                  Circle(
                    circleId: const CircleId('incident-pulse'),
                    center: LatLng(incident.latitude, incident.longitude),
                    radius: _pulseRadiusMeters(tick, incident),
                    fillColor: pulseColor.withValues(alpha: 0.14),
                    strokeWidth: 1,
                    strokeColor: pulseColor.withValues(alpha: 0.45),
                  ),
                );
              }

              return GoogleMap(
                initialCameraPosition: _defaultCamera,
                myLocationButtonEnabled: false,
                mapToolbarEnabled: false,
                compassEnabled: true,
                zoomControlsEnabled: false,
                circles: circles,
                markers: _buildMarkers(),
                polylines: _buildPolylines(),
                onMapCreated: (controller) {
                  _controller = controller;
                  unawaited(_flyToMatchArea());
                },
              );
            },
          ),
          // Simple loading/error fallback overlay if needed
          if (_controller == null && widget.incident != null)
             Positioned.fill(
              child: Container(
                color: AppTheme.surface.withValues(alpha: 0.8),
                child: const Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CircularProgressIndicator(color: AppTheme.accent),
                      SizedBox(height: 16),
                      Text(
                        'Map Loading or API Key Missing...',
                        style: TextStyle(color: AppTheme.textSecondary),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          Positioned(
            top: 14,
            left: 14,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: AppTheme.surface.withValues(alpha: 0.85),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppTheme.border),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.radar_rounded, color: AppTheme.accent, size: 18),
                  SizedBox(width: 8),
                  Text(
                    'Spatial Command Grid',
                    style: TextStyle(
                      color: AppTheme.textPrimary,
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (widget.matchedVolunteers.isNotEmpty)
            Positioned(
              bottom: 24,
              right: 24,
              child: ElevatedButton.icon(
                onPressed: () {
                  final lead = widget.matchedVolunteers.firstWhere((v) => v.teamRole == 'Lead', orElse: () => widget.matchedVolunteers.first);
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                    content: Text('Team Formed: You have been assigned as Lead (${lead.name}) for ${widget.incident?.unCluster ?? "this incident"}. View Strategy Briefing.'),
                    backgroundColor: AppTheme.surfaceElevated,
                  ));
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.urgent,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
                  elevation: 8,
                ),
                icon: const Icon(Icons.rocket_launch_rounded),
                label: const Text('DEPLOY TEAM', style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1.2)),
              ),
            ),
        ],
      ),
    );
  }
}
