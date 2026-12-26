import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:syntropy/core/models/incident_model.dart';
import 'package:syntropy/core/theme/app_colors.dart';
import 'package:syntropy/core/theme/app_text_styles.dart';

class MapScreen extends StatelessWidget {
  final List<IncidentModel> incidents;
  final String? selectedId;
  final ValueChanged<String> onIncidentTap;

  const MapScreen(
      {super.key, required this.incidents, required this.selectedId, required this.onIncidentTap});

  // Softens OpenStreetMap's colours so the markers stand out.
  static const _muted = ColorFilter.matrix([
    0.45, 0.45, 0.08, 0, 8, //
    0.16, 0.74, 0.08, 0, 8, //
    0.16, 0.45, 0.37, 0, 10, //
    0, 0, 0, 1, 0,
  ]);

  @override
  Widget build(BuildContext context) {
    final points = [for (final i in incidents) LatLng(i.latitude, i.longitude)];
    return Stack(children: [
      FlutterMap(
        options: MapOptions(
          initialCenter: const LatLng(12.9716, 77.5946),
          initialZoom: 11,
          initialCameraFit: points.length < 2
              ? null
              : CameraFit.coordinates(
                  coordinates: points, padding: const EdgeInsets.all(48), maxZoom: 13),
          interactionOptions:
              const InteractionOptions(flags: InteractiveFlag.all & ~InteractiveFlag.rotate),
          backgroundColor: AppColors.backgroundTertiary,
        ),
        children: [
          ColorFiltered(
            colorFilter: _muted,
            child: TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'org.syntropy.dashboard',
                maxZoom: 19),
          ),
          MarkerLayer(markers: [
            // Least urgent first, so critical markers are drawn on top.
            for (final i in incidents.reversed)
              Marker(
                point: LatLng(i.latitude, i.longitude),
                width: 44,
                height: 44,
                child: Tooltip(
                  message: "${i.location}, ${i.priority.label.toLowerCase()}",
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => onIncidentTap(i.reportId!),
                    child: Center(child: _Pin(i, selected: i.reportId == selectedId)),
                  ),
                ),
              ),
          ]),
          const SimpleAttributionWidget(source: Text("OpenStreetMap contributors")),
        ],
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
