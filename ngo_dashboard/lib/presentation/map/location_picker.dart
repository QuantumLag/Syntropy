import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:syntropy/core/theme/app_colors.dart';
import 'package:syntropy/core/theme/app_text_styles.dart';
import 'package:syntropy/presentation/map/map_screen.dart';

/// Lets someone mark a spot. Returns null if they cancel.
Future<LatLng?> pickLocation(BuildContext context, {required String title, LatLng? start}) =>
    showDialog<LatLng>(context: context, builder: (_) => _Picker(title: title, start: start));

class _Picker extends StatefulWidget {
  final String title;
  final LatLng? start;
  const _Picker({required this.title, this.start});

  @override
  State<_Picker> createState() => _PickerState();
}

class _PickerState extends State<_Picker> {
  late LatLng? _at = widget.start;

  @override
  Widget build(BuildContext context) => Dialog(
        clipBehavior: Clip.antiAlias,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720, maxHeight: 620),
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(widget.title, style: AppTextStyles.h2),
                const SizedBox(height: 2),
                Text("Zoom in and tap the exact spot.", style: AppTextStyles.bodySmall),
              ]),
            ),
            Expanded(
              child: FlutterMap(
                options: MapOptions(
                  initialCenter: widget.start ?? defaultCenter,
                  initialZoom: widget.start == null ? defaultZoom : 14,
                  interactionOptions: const InteractionOptions(
                      flags: InteractiveFlag.all & ~InteractiveFlag.rotate),
                  backgroundColor: AppColors.backgroundTertiary,
                  onTap: (_, p) => setState(() => _at = p),
                ),
                children: [
                  mapTiles(),
                  if (_at != null)
                    MarkerLayer(markers: [
                      Marker(
                          point: _at!,
                          width: 44,
                          height: 44,
                          alignment: Alignment.topCenter,
                          child: const Icon(Icons.location_on, size: 44, color: AppColors.accentRed)),
                    ]),
                  const SimpleAttributionWidget(source: Text("OpenStreetMap contributors")),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                TextButton(onPressed: () => Navigator.pop(context), child: const Text("Cancel")),
                const SizedBox(width: 8),
                FilledButton(
                    onPressed: _at == null ? null : () => Navigator.pop(context, _at),
                    child: const Text("Use this spot")),
              ]),
            ),
          ]),
        ),
      );
}
