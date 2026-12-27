import 'package:material_ui/material_ui.dart';

import '../../../core/models/routing_models.dart';

enum RoutePickTarget { none, from, to }

class MapRoutePanel extends StatelessWidget {
  const MapRoutePanel({
    super.key,
    required this.pickTarget,
    required this.fromLabel,
    required this.toLabel,
    required this.travelMode,
    required this.locatingGps,
    required this.calculatingRoute,
    required this.hasClearableRoute,
    required this.onPickFrom,
    required this.onPickTo,
    required this.onUseGpsAsFrom,
    required this.onModeChanged,
    required this.onClearRoute,
  });

  final RoutePickTarget pickTarget;
  final String fromLabel;
  final String toLabel;
  final RouteTravelMode travelMode;
  final bool locatingGps;
  final bool calculatingRoute;
  final bool hasClearableRoute;
  final VoidCallback onPickFrom;
  final VoidCallback onPickTo;
  final VoidCallback onUseGpsAsFrom;
  final ValueChanged<RouteTravelMode> onModeChanged;
  final VoidCallback onClearRoute;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      elevation: 5,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: onPickFrom,
                    style: OutlinedButton.styleFrom(
                      side: pickTarget == RoutePickTarget.from
                          ? BorderSide(color: scheme.primary, width: 2)
                          : null,
                    ),
                    icon: const Icon(Icons.trip_origin_rounded, size: 16),
                    label: Text(
                      fromLabel.isEmpty ? 'Kies A (Start)' : 'A: $fromLabel',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                IconButton.filledTonal(
                  tooltip: 'Gebruik mijn GPS als A',
                  onPressed: locatingGps ? null : onUseGpsAsFrom,
                  icon: const Icon(Icons.my_location_rounded, size: 18),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: onPickTo,
                    style: OutlinedButton.styleFrom(
                      side: pickTarget == RoutePickTarget.to
                          ? BorderSide(color: scheme.primary, width: 2)
                          : null,
                    ),
                    icon: const Icon(Icons.flag_rounded, size: 16),
                    label: Text(
                      toLabel.isEmpty ? 'Kies B (Doel)' : 'B: $toLabel',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: SegmentedButton<RouteTravelMode>(
                    showSelectedIcon: false,
                    segments: [
                      for (final m in RouteTravelMode.values)
                        ButtonSegment(
                          value: m,
                          icon: Icon(m.icon, size: 18),
                          label: Text(m.label),
                        ),
                    ],
                    selected: {travelMode},
                    onSelectionChanged: (sel) => onModeChanged(sel.first),
                  ),
                ),
                if (hasClearableRoute) ...[
                  const SizedBox(width: 6),
                  IconButton(
                    tooltip: 'Route wissen',
                    onPressed: onClearRoute,
                    icon: const Icon(Icons.clear_rounded),
                  ),
                ],
              ],
            ),
            if (calculatingRoute) ...[
              const SizedBox(height: 8),
              const LinearProgressIndicator(),
            ],
          ],
        ),
      ),
    );
  }
}
