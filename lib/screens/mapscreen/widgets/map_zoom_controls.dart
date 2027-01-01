import 'package:material_ui/material_ui.dart';

import '../../../widgets/ikredme_button_spinner.dart';

class MapZoomControls extends StatelessWidget {
  const MapZoomControls({
    super.key,
    required this.locatingGps,
    required this.trackingGps,
    required this.followingGps,
    required this.onLocateGps,
    required this.onZoomIn,
    required this.onZoomOut,
    required this.onCenterNetherlands,
  });

  final bool locatingGps;
  final bool trackingGps;
  final bool followingGps;
  final VoidCallback onLocateGps;
  final VoidCallback onZoomIn;
  final VoidCallback onZoomOut;
  final VoidCallback onCenterNetherlands;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final gpsTooltip = !trackingGps
        ? 'Waar ben ik nu? (Live GPS starten)'
        : (followingGps
              ? 'Live GPS actief — tik om te stoppen'
              : 'Centreer op mijn live GPS-locatie');
    final gpsIcon = !trackingGps
        ? Icons.my_location_rounded
        : (followingGps
              ? Icons.gps_fixed_rounded
              : Icons.location_searching_rounded);

    return Column(
      children: [
        FloatingActionButton.small(
          heroTag: 'map_gps',
          tooltip: gpsTooltip,
          backgroundColor: followingGps
              ? scheme.primary
              : (trackingGps ? scheme.primaryContainer : null),
          foregroundColor: followingGps
              ? scheme.onPrimary
              : (trackingGps ? scheme.onPrimaryContainer : null),
          onPressed: locatingGps ? null : onLocateGps,
          child: locatingGps
              ? const IkRedMeButtonSpinner(size: 18)
              : Icon(gpsIcon),
        ),
        const SizedBox(height: 8),
        FloatingActionButton.small(
          heroTag: 'map_zoom_in',
          tooltip: 'Inzoomen',
          onPressed: onZoomIn,
          child: const Icon(Icons.add_rounded),
        ),
        const SizedBox(height: 6),
        FloatingActionButton.small(
          heroTag: 'map_zoom_out',
          tooltip: 'Uitzoomen',
          onPressed: onZoomOut,
          child: const Icon(Icons.remove_rounded),
        ),
        const SizedBox(height: 6),
        FloatingActionButton.small(
          heroTag: 'map_center',
          tooltip: 'Centreer Nederland',
          onPressed: onCenterNetherlands,
          child: const Icon(Icons.center_focus_strong_rounded),
        ),
      ],
    );
  }
}
