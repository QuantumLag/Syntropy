import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:latlong2/latlong.dart';
import 'package:syntropy/core/models/incident_model.dart' as im;
import 'package:syntropy/core/models/priority.dart';
import 'package:syntropy/core/theme/app_colors.dart';
import 'package:syntropy/core/theme/app_text_styles.dart';

class MapScreen extends StatelessWidget {
  final List<im.IncidentModel> incidents;
  final int selectedIndex;
  final Function(int) onIncidentTap;

  const MapScreen({
    super.key,
    required this.incidents,
    required this.selectedIndex,
    required this.onIncidentTap,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        FlutterMap(
          options: MapOptions(
            initialCenter: LatLng(
              incidents.isNotEmpty
                  ? incidents.map((i) => i.latitude!).reduce((a, b) => a + b) /
                      incidents.length
                  : 28.6,
              incidents.isNotEmpty
                  ? incidents.map((i) => i.longitude!).reduce((a, b) => a + b) /
                      incidents.length
                  : 77.2,
            ),
            initialZoom: 11.5,
          ),
          children: [
            TileLayer(
              urlTemplate:
                  'https://{s}.basemaps.cartocdn.com/dark_all/{z}/{x}/{y}{r}.png',
              subdomains: const ['a', 'b', 'c', 'd'],
              additionalOptions: const {'r': '@2x'},
              // Fallback with color filter
              tileBuilder: (context, tileWidget, tile) {
                if (tile.loadError) {
                  return ColorFiltered(
                    colorFilter: const ColorFilter.matrix([
                      -0.2, 0, 0, 0, 30,
                      0, -0.2, 0, 0, 30,
                      0, 0, -0.15, 0, 30,
                      0, 0, 0, 1, 0,
                    ]),
                    child: tileWidget,
                  );
                }
                return tileWidget;
              },
            ),
            MarkerLayer(markers: _buildMarkers()),
          ],
        ),
        _MapTopBar(incidents: incidents),
        Positioned(
          bottom: 20,
          left: 20,
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.backgroundSecondary.withOpacity(0.92),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppColors.borderSubtle),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text("PRIORITY",
                    style: AppTextStyles.label
                        .copyWith(fontSize: 9, letterSpacing: 2.0)),
                const SizedBox(height: 8),
                ...[
                  (AppColors.priorityP1, "P1 · CRITICAL"),
                  (AppColors.priorityP2, "P2 · SEVERE"),
                  (AppColors.priorityP3, "P3 · MODERATE"),
                  (AppColors.priorityP4, "P4 · LOW"),
                  (AppColors.priorityP5, "P5 · MINIMAL"),
                ].map((item) => Padding(
                      padding: const EdgeInsets.only(bottom: 5),
                      child: Row(children: [
                        Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: item.$1,
                            boxShadow: [
                              BoxShadow(
                                  color: item.$1.withOpacity(0.6),
                                  blurRadius: 4)
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(item.$2,
                            style: AppTextStyles.micro.copyWith(
                                fontFamily: GoogleFonts.spaceMono().fontFamily,
                                fontSize: 9,
                                letterSpacing: 0.5)),
                      ]),
                    )),
              ],
            ),
          ),
        )
      ],
    );
  }

  List<Marker> _buildMarkers() {
    return incidents.asMap().entries.map((e) {
      final incident = e.value;
      final isSelected = selectedIndex == e.key;
      return Marker(
        point: LatLng(incident.latitude!, incident.longitude!),
        width: 60,
        height: 60,
        child: GestureDetector(
          onTap: () => onIncidentTap(e.key),
          child: _SyntropyMarker(
            color: incident.priority.color,
            isSelected: isSelected,
            priority: incident.priority,
          ),
        ),
      );
    }).toList();
  }
}

class _MapTopBar extends StatelessWidget {
  final List<im.IncidentModel> incidents;
  const _MapTopBar({required this.incidents});

  @override
  Widget build(BuildContext context) {
    return Positioned(
      top: 20,
      left: 20,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.backgroundSecondary.withOpacity(0.85),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppColors.borderSubtle),
        ),
        child: Row(
          children: [
            const Icon(Icons.grid_view_outlined,
                color: AppColors.accentGreen, size: 16),
            const SizedBox(width: 10),
            Text(
              "SYNTROPY · COMMAND GRID",
              style: AppTextStyles.terminalGreen.copyWith(fontSize: 13),
            ),
            Container(
              margin: const EdgeInsets.only(left: 12),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: AppColors.accentGreenSubtle,
                borderRadius: BorderRadius.circular(4),
                border: Border.all(color: AppColors.accentGreen, width: 1),
              ),
              child: Text(
                "${incidents.length} ACTIVE",
                style: AppTextStyles.terminalGreen
                    .copyWith(fontSize: 9, letterSpacing: 1.5),
              ),
            )
          ],
        ),
      ),
    );
  }
}

class _SyntropyMarker extends StatefulWidget {
  final Color color;
  final bool isSelected;
  final im.PriorityLevel priority;

  const _SyntropyMarker({
    required this.color,
    required this.isSelected,
    required this.priority,
  });

  @override
  State<_SyntropyMarker> createState() => _SyntropyMarkerState();
}

class _SyntropyMarkerState extends State<_SyntropyMarker>
    with TickerProviderStateMixin {
  late final AnimationController _pulseController;
  late final AnimationController _glowController;
  late final Animation<double> _scaleAnim;
  late final Animation<double> _pulseOpacity;
  late final Animation<double> _glowAnim;

  @override
  void initState() {
    super.initState();
    _pulseController =
        AnimationController(vsync: this, duration: const Duration(milliseconds: 1800))
          ..repeat();
    _glowController =
        AnimationController(vsync: this, duration: const Duration(milliseconds: 900))
          ..repeat(reverse: true);

    _scaleAnim = Tween<double>(begin: 1.0, end: 2.2).animate(
        CurvedAnimation(parent: _pulseController, curve: Curves.easeOut));
    _pulseOpacity = Tween<double>(begin: 0.6, end: 0.0).animate(
        CurvedAnimation(parent: _pulseController, curve: Curves.easeOut));
    _glowAnim = Tween<double>(begin: 0.3, end: 1.0).animate(
        CurvedAnimation(parent: _glowController, curve: Curves.easeInOut));
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _glowController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([_pulseController, _glowController]),
      builder: (_, __) => SizedBox(
        width: 60,
        height: 60,
        child: Stack(
          alignment: Alignment.center,
          children: [
            // Outermost pulse ring
            Transform.scale(
              scale: _scaleAnim.value,
              child: Container(
                width: 20,
                height: 20,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: widget.color.withOpacity(_pulseOpacity.value * 0.5),
                ),
              ),
            ),

            // Middle glow ring
            Container(
              width: widget.isSelected ? 32 : 24,
              height: widget.isSelected ? 32 : 24,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: widget.color.withOpacity(_glowAnim.value * 0.2),
                border: Border.all(
                    color: widget.color.withOpacity(_glowAnim.value * 0.6),
                    width: 1),
              ),
            ),

            // Inner filled dot
            Container(
              width: widget.isSelected ? 16 : 12,
              height: widget.isSelected ? 16 : 12,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: widget.color,
                boxShadow: [
                  BoxShadow(
                    color: widget.color.withOpacity(0.8),
                    blurRadius: widget.isSelected ? 12 : 6,
                    spreadRadius: widget.isSelected ? 2 : 0,
                  )
                ],
              ),
            ),

            // Priority label below dot (selected only)
            if (widget.isSelected)
              Positioned(
                bottom: 2,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                  decoration: BoxDecoration(
                    color: AppColors.backgroundSecondary.withOpacity(0.9),
                    borderRadius: BorderRadius.circular(3),
                    border: Border.all(color: widget.color, width: 1),
                  ),
                  child: Text(
                    widget.priority.label,
                    style: AppTextStyles.micro.copyWith(
                        color: widget.color,
                        fontFamily: GoogleFonts.spaceMono().fontFamily,
                        fontWeight: FontWeight.w700,
                        fontSize: 8),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
