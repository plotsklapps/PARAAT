import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/models/paraat_models.dart';
import '../../../core/models/routing_models.dart';
import '../../../core/services/pdok_location_service.dart';
import '../../../core/utils/external_launcher.dart';

Future<void> showMapPoiDetailSheet(
  BuildContext context, {
  required ParaatPlace place,
  required LatLng? gpsPosition,
  required ValueChanged<RouteTravelMode> onCalculateDistance,
}) {
  final placePoint = LatLng(place.lat, place.lng);
  final gpsEstimates = gpsPosition == null
      ? null
      : [
          for (final mode in RouteTravelMode.values)
            PdokLocationService.calculateOfflineEstimate(
              from: gpsPosition,
              to: placePoint,
              mode: mode,
              fromLabel: 'Mijn GPS-locatie',
              toLabel: place.name,
            ),
        ];

  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (sheetCtx) {
      final theme = Theme.of(sheetCtx);
      final scheme = theme.colorScheme;
      final firstEstimate = gpsEstimates?.first;

      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: place.kindColor.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: place.kindColor.withValues(alpha: 0.55),
                      ),
                    ),
                    child: Icon(
                      place.kindIcon,
                      color: place.kindColor,
                      size: 28,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: place.kindColor,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            place.kindLabel.toUpperCase(),
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.4,
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          place.name,
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Card(
                color: scheme.surfaceContainerHigh,
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.location_on_rounded,
                            size: 20,
                            color: scheme.primary,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  place.address != null &&
                                          place.address!.isNotEmpty
                                      ? place.address!
                                      : '${place.region}, Nederland',
                                  style: theme.textTheme.bodyLarge?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Coördinaten: ${place.lat.toStringAsFixed(5)}, ${place.lng.toStringAsFixed(5)}'
                                  '${firstEstimate != null ? ' • ${firstEstimate.directDistanceLabel} (${firstEstimate.compassDirection})' : ''}',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      if (gpsEstimates != null) ...[
                        const Divider(height: 18),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            for (final est in gpsEstimates)
                              Chip(
                                visualDensity: VisualDensity.compact,
                                avatar: Icon(est.mode.icon, size: 16),
                                label: Text(
                                  '${est.mode.label}: ~${est.durationLabel}',
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                      if (place.notes != null && place.notes!.isNotEmpty) ...[
                        const Divider(height: 18),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              Icons.info_outline_rounded,
                              size: 20,
                              color: scheme.primary,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                place.notes!,
                                style: theme.textTheme.bodyMedium,
                              ),
                            ),
                          ],
                        ),
                      ],
                      if (place.phone != null && place.phone!.isNotEmpty) ...[
                        const Divider(height: 20),
                        Row(
                          children: [
                            Icon(
                              Icons.phone_rounded,
                              size: 20,
                              color: scheme.primary,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                place.phone!,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            OutlinedButton.icon(
                              onPressed: () =>
                                  launchPhoneCall(sheetCtx, place.phone!),
                              icon: const Icon(Icons.call_rounded, size: 16),
                              label: const Text('Bel'),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              if (place.emergencyKind == EmergencyPoiKind.aed) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: scheme.errorContainer.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: scheme.error.withValues(alpha: 0.5),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.emergency_rounded,
                        size: 18,
                        color: scheme.error,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Bel bij een hartstilstand altijd direct 112. Bij een afgesloten AED-kast geeft de meldkamer de pincode.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 16),
              Text(
                'Afstand & geschatte reistijd tonen op de kaart (offline):',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  for (var i = 0; i < RouteTravelMode.values.length; i++) ...[
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () {
                          final mode = RouteTravelMode.values[i];
                          Navigator.of(sheetCtx).pop();
                          onCalculateDistance(mode);
                        },
                        icon: Icon(RouteTravelMode.values[i].icon, size: 18),
                        label: Text(RouteTravelMode.values[i].label),
                      ),
                    ),
                    if (i < RouteTravelMode.values.length - 1)
                      const SizedBox(width: 8),
                  ],
                ],
              ),
            ],
          ),
        ),
      );
    },
  );
}
