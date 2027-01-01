import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/ikredme_place.dart';
import '../../models/nl_alert.dart';
import '../../models/routing_models.dart';
import '../../utils/ui_helpers.dart';
import 'widgets/live_gps_marker_widget.dart';

/// Bouwt alle kaartlagen (POI-markers, A/B-route-pins, GPS-marker, meetpunten,
/// NL-Alert-polygonen en routepolylines) op basis van de huidige kaartstatus.
abstract final class MapMarkerBuilder {
  static List<Marker> buildMarkers({
    required List<IkRedMePlace> emergencyPois,
    required Set<EmergencyPoiKind> enabledPoiKinds,
    required LatLngBounds? visibleBounds,
    required double currentZoom,
    required IkRedMePlace? selectedPlace,
    required LatLng? pointFrom,
    required LatLng? pointTo,
    required LatLng? gpsPosition,
    required double? effectiveHeading,
    required List<LatLng> measurePoints,
    required ColorScheme scheme,
    required ValueChanged<IkRedMePlace> onTapPlace,
  }) {
    final singleCategoryFocused = enabledPoiKinds.length == 1;
    final maxMarkersOnScreen = currentZoom >= 12.0
        ? 350
        : (currentZoom >= 9.5 ? 200 : 120);

    final displayedPois = <IkRedMePlace>[];
    for (final place in emergencyPois) {
      final kind = place.emergencyKind;
      if (kind == null || !enabledPoiKinds.contains(kind)) continue;
      if (!singleCategoryFocused && currentZoom < kind.minOverviewZoom) {
        continue;
      }
      if (visibleBounds != null &&
          !visibleBounds.contains(LatLng(place.lat, place.lng))) {
        continue;
      }
      displayedPois.add(place);
      if (displayedPois.length >= maxMarkersOnScreen) break;
    }

    return <Marker>[
      for (final place in displayedPois)
        Marker(
          point: LatLng(place.lat, place.lng),
          width: selectedPlace == place ? 42 : (currentZoom >= 11 ? 34 : 28),
          height: selectedPlace == place ? 42 : (currentZoom >= 11 ? 34 : 28),
          child: GestureDetector(
            onTap: () => onTapPlace(place),
            child: Tooltip(
              message: '${place.name} (${place.kindLabel})',
              child: Container(
                decoration: BoxDecoration(
                  color: place.kindColorFor(scheme),
                  shape: BoxShape.circle,
                  border: Border.all(color: scheme.surface, width: 2),
                  boxShadow: [
                    BoxShadow(
                      color: scheme.shadow.withValues(alpha: 0.45),
                      blurRadius: 4,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Icon(
                  place.kindIcon,
                  size: selectedPlace == place
                      ? 22
                      : (currentZoom >= 11 ? 18 : 14),
                  color: scheme.onPrimary,
                ),
              ),
            ),
          ),
        ),
      if (pointFrom != null)
        _pinMarker(pointFrom, 'A', ikRedMeSuccessColor(scheme), scheme),
      if (pointTo != null) _pinMarker(pointTo, 'B', scheme.primary, scheme),
      if (gpsPosition != null)
        Marker(
          point: gpsPosition,
          width: 56,
          height: 56,
          child: LiveGpsMarkerWidget(headingDegrees: effectiveHeading),
        ),
      for (var i = 0; i < measurePoints.length; i++)
        Marker(
          point: measurePoints[i],
          width: 24,
          height: 24,
          child: Container(
            decoration: BoxDecoration(
              color: scheme.primary,
              shape: BoxShape.circle,
              border: Border.all(color: scheme.surface, width: 2),
            ),
            child: Center(
              child: Text(
                '${i + 1}',
                style: TextStyle(
                  color: scheme.onPrimary,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ),
    ];
  }

  static Marker _pinMarker(
    LatLng point,
    String letter,
    Color color,
    ColorScheme scheme,
  ) {
    return Marker(
      point: point,
      width: 36,
      height: 36,
      child: Container(
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(color: scheme.surface, width: 2.5),
          boxShadow: [
            BoxShadow(
              color: scheme.shadow.withValues(alpha: 0.54),
              blurRadius: 4,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Center(
          child: Text(
            letter,
            style: TextStyle(
              color: scheme.onPrimary,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
      ),
    );
  }

  static List<Polygon> buildNlAlertPolygons({
    required List<NlAlertItem> activeNlAlerts,
    required NlAlertItem? highlightedAlert,
    required ColorScheme scheme,
  }) {
    return <Polygon>[
      for (final alert in {...activeNlAlerts, ?highlightedAlert})
        if (alert.polygon.length >= 3)
          Polygon(
            points: alert.polygon,
            color: scheme.error.withValues(alpha: 0.24),
            borderColor: scheme.error,
            borderStrokeWidth: 2.5,
          ),
    ];
  }

  static List<Polyline> buildRoutePolylines({
    required IkRedMeDistanceEstimate estimate,
    required ColorScheme scheme,
  }) {
    return <Polyline>[
      Polyline(
        points: estimate.points,
        color: estimate.isOfflineFallback
            ? scheme.onSecondaryContainer
            : scheme.onPrimaryContainer,
        strokeWidth: 9,
      ),
      Polyline(
        points: estimate.points,
        color: estimate.isOfflineFallback ? scheme.secondary : scheme.primary,
        strokeWidth: 5,
      ),
    ];
  }
}
