import 'package:material_ui/material_ui.dart';

import '../../../models/routing_models.dart';
import '../../../widgets/paraat_button_spinner.dart';
import '../../../widgets/paraat_inline_loading_banner.dart';

enum RoutePickTarget { none, from, to }

/// Paneel om 100% offline de afstand, windrichting en geschatte reistijd tussen A en B te berekenen.
class MapRoutePanel extends StatelessWidget {
  const MapRoutePanel({
    super.key,
    required this.pickTarget,
    required this.fromLabel,
    required this.toLabel,
    required this.travelMode,
    required this.locatingGps,
    required this.calculatingRoute,
    required this.hasClearableSelection,
    required this.onPickFrom,
    required this.onPickTo,
    required this.onUseGpsAsFrom,
    required this.onModeChanged,
    required this.onClear,
  });

  final RoutePickTarget pickTarget;
  final String fromLabel;
  final String toLabel;
  final RouteTravelMode travelMode;
  final bool locatingGps;
  final bool calculatingRoute;
  final bool hasClearableSelection;
  final VoidCallback onPickFrom;
  final VoidCallback onPickTo;
  final VoidCallback onUseGpsAsFrom;
  final ValueChanged<RouteTravelMode> onModeChanged;
  final VoidCallback onClear;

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
                  tooltip: locatingGps
                      ? 'GPS-locatie ophalen...'
                      : 'Gebruik mijn huidige GPS-locatie als A',
                  onPressed: locatingGps ? null : onUseGpsAsFrom,
                  icon: locatingGps
                      ? const ParaatButtonSpinner(size: 18)
                      : const Icon(Icons.my_location_rounded, size: 18),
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
                if (hasClearableSelection) ...[
                  const SizedBox(width: 6),
                  IconButton(
                    tooltip: 'Route wissen',
                    onPressed: onClear,
                    icon: const Icon(Icons.clear_rounded),
                  ),
                ],
              ],
            ),
            if (locatingGps || calculatingRoute) ...[
              const SizedBox(height: 8),
              ParaatInlineLoadingBanner(
                message: locatingGps
                    ? 'GPS-locatie ophalen...'
                    : 'Route berekenen (${travelMode.label})...',
              ),
            ],
          ],
        ),
      ),
    );
  }
}
