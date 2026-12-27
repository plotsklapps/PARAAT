import 'package:material_ui/material_ui.dart';

import '../../../core/models/paraat_models.dart';
import '../../../core/models/routing_models.dart';
import '../../../core/utils/formatters.dart';

class BasicMapUpgradeBanner extends StatelessWidget {
  const BasicMapUpgradeBanner({
    super.key,
    required this.onDownload,
    required this.onDismiss,
  });

  final VoidCallback onDownload;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Card(
      elevation: 4,
      color: scheme.surfaceContainerHigh,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: scheme.primary.withValues(alpha: 0.55)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
        child: Row(
          children: [
            Icon(Icons.download_for_offline_rounded, color: scheme.primary),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Compacte offline basiskaart actief. Download het volledige offline Nederland-kaartpakket voor meer detail zonder internet.',
                style: theme.textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: 6),
            FilledButton(
              onPressed: onDownload,
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 36),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                textStyle: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              child: const Text('Download'),
            ),
            IconButton(
              tooltip: 'Sluiten',
              visualDensity: VisualDensity.compact,
              onPressed: onDismiss,
              icon: const Icon(Icons.close_rounded, size: 18),
            ),
          ],
        ),
      ),
    );
  }
}

class MapControlsOverlay extends StatelessWidget {
  const MapControlsOverlay({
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
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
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

class MapScaleBar extends StatelessWidget {
  const MapScaleBar({
    super.key,
    required this.label,
    required this.widthPx,
    required this.zoom,
    required this.isOnlinePdok,
    required this.onTapAttribution,
  });

  final String label;
  final double widthPx;
  final double zoom;
  final bool isOnlinePdok;
  final VoidCallback onTapAttribution;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final sourceLabel = isOnlinePdok
        ? '© Kadaster (PDOK) • © OSM-bijdragers'
        : '© OpenStreetMap-bijdragers';

    return Material(
      color: scheme.surfaceContainerLow.withValues(alpha: 0.92),
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTapAttribution,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: scheme.outlineVariant),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$label • Zoom ${zoom.toStringAsFixed(1)} • $sourceLabel',
                style: theme.textTheme.labelSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Container(
                width: widthPx,
                height: 4,
                decoration: BoxDecoration(
                  color: scheme.primary,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class DistanceEstimateBottomCard extends StatelessWidget {
  const DistanceEstimateBottomCard({
    super.key,
    required this.estimate,
    required this.onClose,
  });

  final ParaatDistanceEstimate estimate;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Card(
      elevation: 5,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: scheme.primary.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(estimate.mode.icon, color: scheme.primary),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    estimate.isOfflineFallback
                        ? '~${estimate.durationLabel}  •  ${estimate.directDistanceLabel} (${estimate.compassDirection})'
                        : '${estimate.durationLabel}  •  ${estimate.estimatedRoadDistanceLabel}',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    estimate.isOfflineFallback
                        ? '${estimate.fromLabel} → ${estimate.toLabel} • '
                              'Offline schatting (ca. ${estimate.estimatedRoadDistanceLabel} over de weg)'
                        : '${estimate.fromLabel} → ${estimate.toLabel} • '
                              '${estimate.mode.label}-route (OpenRouteService)',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Sluiten',
              onPressed: onClose,
              icon: const Icon(Icons.close_rounded),
            ),
          ],
        ),
      ),
    );
  }
}

class MeasureDistanceBottomCard extends StatelessWidget {
  const MeasureDistanceBottomCard({
    super.key,
    required this.pointCount,
    required this.totalMeters,
    required this.onClear,
  });

  final int pointCount;
  final double totalMeters;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Card(
      elevation: 4,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            Icon(Icons.straighten_rounded, color: scheme.primary),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    pointCount < 2
                        ? 'Tik op 2 of meer punten op de kaart'
                        : 'Gemeten afstand: ${formatDistanceMeters(totalMeters)}',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    'Hemelsbreed over $pointCount punt(en)',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            if (pointCount > 0)
              TextButton(onPressed: onClear, child: const Text('Wis')),
          ],
        ),
      ),
    );
  }
}

class SelectedPlaceBottomCard extends StatelessWidget {
  const SelectedPlaceBottomCard({
    super.key,
    required this.place,
    required this.onCalculateDistance,
    required this.onClose,
  });

  final ParaatPlace place;
  final VoidCallback onCalculateDistance;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 4,
      child: ListTile(
        leading: Icon(place.kindIcon, color: place.kindColor, size: 30),
        title: Text(
          place.name,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
          '${place.subtitle} • '
          '${place.lat.toStringAsFixed(4)}, ${place.lng.toStringAsFixed(4)}',
        ),
        trailing: Wrap(
          spacing: 4,
          children: [
            FilledButton.icon(
              onPressed: onCalculateDistance,
              icon: const Icon(Icons.route_rounded, size: 18),
              label: const Text('Route'),
            ),
            IconButton(
              onPressed: onClose,
              icon: const Icon(Icons.close_rounded),
            ),
          ],
        ),
      ),
    );
  }
}
