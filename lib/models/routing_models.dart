import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../services/location/compass_service.dart';
import '../utils/formatters.dart';

enum RoutePickTarget { none, from, to }

enum RouteTravelMode {
  car(
    id: 'car',
    label: 'Auto',
    orsProfile: 'driving-car',
    icon: Icons.directions_car_rounded,
    offlineSpeedKmh: 55.0,
  ),
  bike(
    id: 'bike',
    label: 'Fiets',
    orsProfile: 'cycling-regular',
    icon: Icons.directions_bike_rounded,
    offlineSpeedKmh: 16.0,
  ),
  foot(
    id: 'foot',
    label: 'Lopen',
    orsProfile: 'foot-walking',
    icon: Icons.directions_walk_rounded,
    offlineSpeedKmh: 4.8,
  );

  const RouteTravelMode({
    required this.id,
    required this.label,
    required this.orsProfile,
    required this.icon,
    required this.offlineSpeedKmh,
  });

  final String id;
  final String label;
  final String orsProfile;
  final IconData icon;
  final double offlineSpeedKmh;
}

/// Eén stap uit de Nederlandse ANWB-stappenlijst van OpenRouteService.
class IkRedMeRouteStep {
  const IkRedMeRouteStep({
    required this.instruction,
    required this.roadName,
    required this.distanceMeters,
    required this.durationSeconds,
    required this.type,
  });

  final String instruction;
  final String roadName;
  final double distanceMeters;
  final double durationSeconds;
  final int type;

  String get distanceLabel => formatDistanceMeters(distanceMeters);

  IconData get icon => switch (type) {
    0 => Icons.turn_left_rounded,
    1 => Icons.turn_right_rounded,
    2 => Icons.turn_sharp_left_rounded,
    3 => Icons.turn_sharp_right_rounded,
    4 || 12 => Icons.turn_slight_left_rounded,
    5 || 13 => Icons.turn_slight_right_rounded,
    6 => Icons.straight_rounded,
    7 || 8 => Icons.roundabout_right_rounded,
    9 => Icons.u_turn_left_rounded,
    10 => Icons.flag_rounded,
    11 => Icons.trip_origin_rounded,
    _ => Icons.directions_rounded,
  };
}

/// Berekende route (online over echte wegen/fietspaden via OpenRouteService,
/// of offline directe afstands-, kompas- en reistijdschatting als vangnet).
class IkRedMeDistanceEstimate {
  const IkRedMeDistanceEstimate({
    required this.points,
    required this.directMeters,
    required this.estimatedRoadMeters,
    required this.durationSeconds,
    required this.bearingDegrees,
    required this.mode,
    required this.fromLabel,
    required this.toLabel,
    required this.isOfflineFallback,
    this.steps = const [],
  });

  final List<LatLng> points;
  final double directMeters;
  final double estimatedRoadMeters;
  final double durationSeconds;
  final double bearingDegrees;
  final RouteTravelMode mode;
  final String fromLabel;
  final String toLabel;
  final bool isOfflineFallback;
  final List<IkRedMeRouteStep> steps;

  LatLng get destination => points.last;

  String get directDistanceLabel => formatDistanceMeters(directMeters);

  String get estimatedRoadDistanceLabel =>
      formatDistanceMeters(estimatedRoadMeters);

  String get durationLabel => formatDurationSeconds(durationSeconds);

  /// Nederlandse windrichting op basis van kompasgraden (0–360°).
  String get compassDirection => compassDirectionDutch(bearingDegrees);
}

class MapReleaseManifest {
  const MapReleaseManifest({
    required this.version,
    required this.releasedAt,
    required this.pmtilesUrl,
    required this.sizeBytes,
    required this.minZoom,
    required this.maxZoom,
    this.placesUrl = '',
    this.placesSizeBytes = 0,
    this.placesCount = 0,
    this.radioStreamsUrl = '',
    this.radioStreamsCount = 0,
    this.notes = '',
  });

  final String version;
  final String releasedAt;
  final String pmtilesUrl;
  final int sizeBytes;
  final int minZoom;
  final int maxZoom;
  final String placesUrl;
  final int placesSizeBytes;
  final int placesCount;
  final String radioStreamsUrl;
  final int radioStreamsCount;
  final String notes;

  String get sizeLabel => formatByteSize(sizeBytes);

  String get placesSizeLabel =>
      placesSizeBytes <= 0 ? '~1,7 MB' : formatMegabytes(placesSizeBytes);

  factory MapReleaseManifest.fromJson(Map<String, dynamic> json) {
    return MapReleaseManifest(
      version: json['version'] as String? ?? 'onbekend',
      releasedAt: json['releasedAt'] as String? ?? '',
      pmtilesUrl: json['pmtilesUrl'] as String? ?? '',
      sizeBytes: (json['sizeBytes'] as num?)?.toInt() ?? 0,
      minZoom: (json['minZoom'] as num?)?.toInt() ?? 6,
      maxZoom: (json['maxZoom'] as num?)?.toInt() ?? 13,
      placesUrl: json['placesUrl'] as String? ?? '',
      placesSizeBytes: (json['placesSizeBytes'] as num?)?.toInt() ?? 0,
      placesCount: (json['placesCount'] as num?)?.toInt() ?? 0,
      radioStreamsUrl: json['radioStreamsUrl'] as String? ?? '',
      radioStreamsCount: (json['radioStreamsCount'] as num?)?.toInt() ?? 0,
      notes: json['notes'] as String? ?? '',
    );
  }
}
