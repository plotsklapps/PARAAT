import 'package:material_ui/material_ui.dart';

import '../../../models/ikredme_place.dart';
import '../../../widgets/ikredme_button_spinner.dart';

class MapFilterBar extends StatelessWidget {
  const MapFilterBar({
    super.key,
    required this.locatingGps,
    required this.trackingGps,
    required this.distancePanelOpen,
    required this.onlinePdok,
    required this.usingDownloadedPmtiles,
    required this.enabledPoiKinds,
    required this.measureMode,
    required this.onToggleGps,
    required this.onToggleDistancePanel,
    required this.onToggleOfflineMap,
    required this.onTogglePoiKind,
    required this.onToggleMeasureMode,
    required this.onOpenLegend,
  });

  final bool locatingGps;
  final bool trackingGps;
  final bool distancePanelOpen;
  final bool onlinePdok;
  final bool usingDownloadedPmtiles;
  final Set<EmergencyPoiKind> enabledPoiKinds;
  final bool measureMode;
  final VoidCallback onToggleGps;
  final ValueChanged<bool> onToggleDistancePanel;
  final VoidCallback onToggleOfflineMap;
  final void Function(EmergencyPoiKind kind, bool selected) onTogglePoiKind;
  final ValueChanged<bool> onToggleMeasureMode;
  final VoidCallback onOpenLegend;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          FilterChip(
            avatar: locatingGps
                ? const IkRedMeButtonSpinner(size: 14, strokeWidth: 2)
                : Icon(
                    trackingGps
                        ? Icons.gps_fixed_rounded
                        : Icons.my_location_rounded,
                    size: 16,
                  ),
            label: Text(
              locatingGps
                  ? 'GPS ophalen...'
                  : (trackingGps ? 'Live GPS aan' : 'Waar ben ik nu?'),
            ),
            selected: trackingGps,
            onSelected: locatingGps ? null : (_) => onToggleGps(),
          ),
          const SizedBox(width: 6),
          FilterChip(
            avatar: const Icon(Icons.route_rounded, size: 16),
            label: const Text('Route A→B'),
            selected: distancePanelOpen,
            onSelected: onToggleDistancePanel,
          ),
          const SizedBox(width: 6),
          FilterChip(
            avatar: Icon(
              onlinePdok ? Icons.public_rounded : Icons.offline_pin_rounded,
              size: 16,
            ),
            label: Text(
              onlinePdok
                  ? 'Kadaster Online'
                  : (usingDownloadedPmtiles ? 'Offline NL' : 'Offline basis'),
            ),
            selected: !onlinePdok,
            onSelected: (_) => onToggleOfflineMap(),
          ),
          for (final kind in EmergencyPoiKind.values) ...[
            const SizedBox(width: 6),
            FilterChip(
              avatar: Icon(kind.icon, size: 16, color: kind.colorFor(scheme)),
              label: Text(kind.filterLabel),
              selected: enabledPoiKinds.contains(kind),
              onSelected: (selected) => onTogglePoiKind(kind, selected),
            ),
          ],
          const SizedBox(width: 6),
          FilterChip(
            avatar: const Icon(Icons.straighten_rounded, size: 16),
            label: const Text('Meten'),
            selected: measureMode,
            onSelected: onToggleMeasureMode,
          ),
          const SizedBox(width: 6),
          ActionChip(
            avatar: const Icon(Icons.layers_rounded, size: 16),
            label: const Text('Legenda'),
            onPressed: onOpenLegend,
          ),
        ],
      ),
    );
  }
}
