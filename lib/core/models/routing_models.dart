import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../utils/formatters.dart';

enum RouteTravelMode {
  car(
    id: 'car',
    label: 'Auto',
    icon: Icons.directions_car_rounded,
    offlineSpeedKmh: 55.0,
  ),
  bike(
    id: 'bike',
    label: 'Fiets',
    icon: Icons.directions_bike_rounded,
    offlineSpeedKmh: 16.0,
  ),
  foot(
    id: 'foot',
    label: 'Lopen',
    icon: Icons.directions_walk_rounded,
    offlineSpeedKmh: 4.8,
  );

  const RouteTravelMode({
    required this.id,
    required this.label,
    required this.icon,
    required this.offlineSpeedKmh,
  });

  final String id;
  final String label;
  final IconData icon;
  final double offlineSpeedKmh;
}

/// Offline berekende afstand, kompasrichting en verwachte reistijd tussen punt A en B.
class ParaatDistanceEstimate {
  const ParaatDistanceEstimate({
    required this.from,
    required this.to,
    required this.directMeters,
    required this.estimatedRoadMeters,
    required this.durationSeconds,
    required this.bearingDegrees,
    required this.mode,
    required this.fromLabel,
    required this.toLabel,
  });

  final LatLng from;
  final LatLng to;
  final double directMeters;
  final double estimatedRoadMeters;
  final double durationSeconds;
  final double bearingDegrees;
  final RouteTravelMode mode;
  final String fromLabel;
  final String toLabel;

  List<LatLng> get points => [from, to];

  String get directDistanceLabel => formatDistanceMeters(directMeters);

  String get estimatedRoadDistanceLabel =>
      formatDistanceMeters(estimatedRoadMeters);

  String get durationLabel => formatDurationSeconds(durationSeconds);

  /// Nederlandse windrichting op basis van kompasgraden (0–360°).
  String get compassDirection {
    const directions = ['N', 'NO', 'O', 'ZO', 'Z', 'ZW', 'W', 'NW'];
    final normalized = ((bearingDegrees % 360) + 360) % 360;
    final index = ((normalized + 22.5) ~/ 45) % 8;
    return directions[index];
  }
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
      notes: json['notes'] as String? ?? '',
    );
  }
}
