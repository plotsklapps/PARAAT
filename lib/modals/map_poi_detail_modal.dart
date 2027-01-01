import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../models/ikredme_place.dart';
import '../models/routing_models.dart';
import '../services/location/pdok_location_service.dart';
import '../utils/external_launcher.dart';
import 'ikredme_bottom_sheet.dart';

Future<void> showMapPoiDetailSheet(
  BuildContext context, {
  required IkRedMePlace place,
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

  return showIkRedMeModalBottomSheet<void>(
    context: context,
    builder: (sheetCtx) {
      final theme = Theme.of(sheetCtx);
      final scheme = theme.colorScheme;
      final placeColor = place.kindColorFor(scheme);
      final firstEstimate = gpsEstimates?.first;

      return IkRedMeBottomSheetFrame(
        header: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              radius: 26,
              backgroundColor: placeColor.withValues(alpha: 0.18),
              foregroundColor: placeColor,
              child: Icon(place.kindIcon, size: 28),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Chip(
                    visualDensity: VisualDensity.compact,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    color: WidgetStatePropertyAll(placeColor),
                    side: BorderSide(color: placeColor),
                    label: Text(
                      place.kindLabel.toUpperCase(),
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onPrimary,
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
        body: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Card(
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
                                style: theme.textTheme.bodySmall,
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
              Card.filled(
                margin: EdgeInsets.zero,
                color: scheme.errorContainer,
                child: ListTile(
                  dense: true,
                  leading: Icon(
                    Icons.emergency_rounded,
                    color: scheme.onErrorContainer,
                  ),
                  title: Text(
                    'Bel bij een hartstilstand altijd direct 112. Bij een afgesloten AED-kast geeft de meldkamer de pincode.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onErrorContainer,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 16),
            Text(
              'Route (afstand & reistijd) tonen op de kaart:',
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
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () {
                  Navigator.of(sheetCtx).pop();
                  launchExternalNavigation(
                    context,
                    lat: place.lat,
                    lng: place.lng,
                    label: place.name,
                  );
                },
                icon: const Icon(Icons.open_in_new_rounded, size: 18),
                label: const Text('Open in eigen navigatie-app (online)'),
              ),
            ),
          ],
        ),
      );
    },
  );
}
