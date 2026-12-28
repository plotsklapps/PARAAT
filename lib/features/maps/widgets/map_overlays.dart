import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/models/paraat_models.dart';
import '../../../core/models/routing_models.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/paraat_common_widgets.dart';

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
              ? const ParaatButtonSpinner(size: 18)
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

/// Berekent een vloeiend meebewegende kaart-schaalbalk (1-2-5 reeks van 5 m
/// t/m 200 km) voor de gegeven breedtegraad en zoomfactor.
({double widthPx, String label}) computeMapScaleBar({
  required double latitude,
  required double zoom,
}) {
  final metersPerPixel =
      156543.03392 * math.cos(latitude * math.pi / 180.0) / math.pow(2.0, zoom);
  const candidatesMeters = <double>[
    5,
    10,
    20,
    50,
    100,
    200,
    500,
    1000,
    2000,
    5000,
    10000,
    20000,
    50000,
    100000,
    200000,
  ];
  for (final m in candidatesMeters) {
    final px = m / metersPerPixel;
    if (px >= 48 && px <= 130) {
      final label = m >= 1000 ? '${(m / 1000).round()} km' : '${m.round()} m';
      return (widthPx: px, label: label);
    }
  }
  return (widthPx: 80, label: formatDistanceMeters(80 * metersPerPixel));
}

class MapScaleBar extends StatelessWidget {
  const MapScaleBar({
    super.key,
    required this.label,
    required this.widthPx,
    required this.onTapAttribution,
  });

  final String label;
  final double widthPx;
  final VoidCallback onTapAttribution;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final barColor = scheme.onSurface.withValues(alpha: 0.85);
    final pillColor = scheme.surfaceContainerLow.withValues(alpha: 0.88);
    final borderColor = scheme.outlineVariant.withValues(alpha: 0.8);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
          decoration: BoxDecoration(
            color: pillColor,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: borderColor),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: theme.textTheme.labelSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  height: 1.1,
                ),
              ),
              const SizedBox(height: 3),
              SizedBox(
                width: widthPx,
                height: 7,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    border: Border(
                      left: BorderSide(color: barColor, width: 2),
                      right: BorderSide(color: barColor, width: 2),
                      bottom: BorderSide(color: barColor, width: 2),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 6),
        Tooltip(
          message: 'Kaartlegenda & bronnen',
          child: Semantics(
            button: true,
            label: 'Kaartlegenda en licenties',
            child: Material(
              color: pillColor,
              borderRadius: BorderRadius.circular(10),
              child: InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: onTapAttribution,
                child: Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: borderColor),
                  ),
                  child: Icon(
                    Icons.copyright_rounded,
                    size: 16,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class DistanceEstimateBottomCard extends StatelessWidget {
  const DistanceEstimateBottomCard({
    super.key,
    required this.estimate,
    required this.onOpenCompass,
    required this.onOpenSteps,
    required this.onOpenExternalNav,
    required this.onClose,
  });

  final ParaatDistanceEstimate estimate;
  final VoidCallback onOpenCompass;
  final VoidCallback onOpenSteps;
  final VoidCallback onOpenExternalNav;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final hasSteps = estimate.steps.isNotEmpty;

    return Card(
      elevation: 6,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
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
                                  '${estimate.mode.label}-route',
                        maxLines: 1,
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
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: onOpenCompass,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 42),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      textStyle: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    icon: const Icon(Icons.explore_rounded, size: 18),
                    label: const Text('Noodkompas'),
                  ),
                ),
                if (hasSteps) ...[
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    onPressed: onOpenSteps,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 42),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                    ),
                    icon: const Icon(
                      Icons.format_list_numbered_rounded,
                      size: 18,
                    ),
                    label: Text('Stappen (${estimate.steps.length})'),
                  ),
                ],
                const SizedBox(width: 6),
                IconButton.outlined(
                  tooltip: 'Open in eigen navigatie-app (online)',
                  onPressed: onOpenExternalNav,
                  icon: const Icon(Icons.open_in_new_rounded, size: 19),
                ),
              ],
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
