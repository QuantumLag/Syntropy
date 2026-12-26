import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:syntropy/core/models/incident_model.dart';
import 'package:syntropy/core/theme/app_colors.dart';
import 'package:syntropy/core/theme/app_text_styles.dart';

/// Shown until there is something to zoom to: where the organisation works.
LatLng defaultCenter = const LatLng(12.9716, 77.5946);
double defaultZoom = 11;

void setWorkingArea(Map<String, dynamic> organisation) {
  final lat = organisation['latitude'], lng = organisation['longitude'];
  if (lat is! num || lng is! num) return;
  defaultCenter = LatLng(lat.toDouble(), lng.toDouble());
  final km = organisation['radius_km'];
  defaultZoom = switch (km is num ? km : 0) { 0 => 5, <= 15 => 12, <= 50 => 11, <= 150 => 9, _ => 7 };
}

// Softens OpenStreetMap's colours so the markers stand out.
const _muted = ColorFilter.matrix([
  0.45, 0.45, 0.08, 0, 8, //
  0.16, 0.74, 0.08, 0, 8, //
  0.16, 0.45, 0.37, 0, 10, //
  0, 0, 0, 1, 0,
]);

Widget mapTiles() => ColorFiltered(
      colorFilter: _muted,
      child: TileLayer(
          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          userAgentPackageName: 'org.syntropy.dashboard',
          maxZoom: 19),
    );

class MapScreen extends StatefulWidget {
  final List<IncidentModel> incidents;
  final String? selectedId;
  final ValueChanged<String> onIncidentTap;

  const MapScreen(
      {super.key, required this.incidents, required this.selectedId, required this.onIncidentTap});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  final _map = MapController();

  @override
  void dispose() {
    _map.dispose();
    super.dispose();
  }

  static LatLng? _selectedPoint(MapScreen w) {
    final i = w.incidents.where((i) => i.reportId == w.selectedId).firstOrNull;
    return i == null || !i.hasLocation ? null : LatLng(i.latitude!, i.longitude!);
  }

  /// Bring a newly selected, or newly placed, incident into view.
  @override
  void didUpdateWidget(MapScreen old) {
    super.didUpdateWidget(old);
    final to = _selectedPoint(widget);
    if (to == null || to == _selectedPoint(old)) return;
    // After layout, because the detail panel narrows the map.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !_map.camera.visibleBounds.contains(to)) {
        _map.move(to, _map.camera.zoom < 10 ? 10 : _map.camera.zoom);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final placed = widget.incidents.where((i) => i.hasLocation).toList();
    final missing = widget.incidents.length - placed.length;
    final points = [for (final i in placed) LatLng(i.latitude!, i.longitude!)];
    return Stack(children: [
      FlutterMap(
        mapController: _map,
        options: MapOptions(
          initialCenter: points.firstOrNull ?? defaultCenter,
          initialZoom: points.isEmpty ? defaultZoom : 11,
          initialCameraFit: points.length < 2
              ? null
              : CameraFit.coordinates(
                  coordinates: points, padding: const EdgeInsets.all(48), maxZoom: 13),
          interactionOptions:
              const InteractionOptions(flags: InteractiveFlag.all & ~InteractiveFlag.rotate),
          backgroundColor: AppColors.backgroundTertiary,
        ),
        children: [
          mapTiles(),
          MarkerLayer(markers: [
            // Least urgent first, so critical markers are drawn on top.
            for (final i in placed.reversed)
              Marker(
                point: LatLng(i.latitude!, i.longitude!),
                width: 44,
                height: 44,
                child: Tooltip(
                  message: "${i.location}, ${i.priority.label.toLowerCase()}",
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => widget.onIncidentTap(i.reportId!),
                    child: Center(child: _Pin(i, selected: i.reportId == widget.selectedId)),
                  ),
                ),
              ),
          ]),
          const SimpleAttributionWidget(source: Text("OpenStreetMap contributors")),
        ],
      ),
      if (missing > 0)
        Positioned(
          left: 16,
          top: 16,
          child: Material(
            color: AppColors.backgroundSecondary,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
                side: const BorderSide(color: AppColors.borderSubtle)),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.location_off_outlined, size: 16, color: AppColors.accentAmber),
                const SizedBox(width: 8),
                Text("$missing not on the map: location not confirmed", style: AppTextStyles.micro),
              ]),
            ),
          ),
        ),
      Positioned(
        left: 16,
        bottom: 16,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
              color: AppColors.backgroundSecondary,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.borderSubtle)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (final p in PriorityLevel.values)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.circle, size: 10, color: p.color),
                  const SizedBox(width: 8),
                  Text(p.label, style: AppTextStyles.micro),
                ]),
              ),
          ]),
        ),
      ),
    ]);
  }
}

class _Pin extends StatelessWidget {
  final IncidentModel incident;
  final bool selected;
  const _Pin(this.incident, {required this.selected});

  @override
  Widget build(BuildContext context) => AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        width: selected ? 38 : 28,
        height: selected ? 38 : 28,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: incident.priority.color,
          border: Border.all(color: Colors.white, width: 2),
          boxShadow: const [
            BoxShadow(color: Color(0x40000000), blurRadius: 4, offset: Offset(0, 1))
          ],
        ),
        child: Icon(incident.cluster.icon, size: selected ? 20 : 15, color: Colors.white),
      );
}
