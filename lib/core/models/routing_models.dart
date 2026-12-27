import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

enum RouteTravelMode {
  car(
    id: 'car',
    label: 'Auto',
    osrmService: 'routed-car',
    icon: Icons.directions_car_rounded,
    offlineSpeedKmh: 55.0,
  ),
  bike(
    id: 'bike',
    label: 'Fiets',
    osrmService: 'routed-bike',
    icon: Icons.directions_bike_rounded,
    offlineSpeedKmh: 16.0,
  ),
  foot(
    id: 'foot',
    label: 'Lopen',
    osrmService: 'routed-foot',
    icon: Icons.directions_walk_rounded,
    offlineSpeedKmh: 4.8,
  );

  const RouteTravelMode({
    required this.id,
    required this.label,
    required this.osrmService,
    required this.icon,
    required this.offlineSpeedKmh,
  });

  final String id;
  final String label;
  final String osrmService;
  final IconData icon;
  final double offlineSpeedKmh;

  static RouteTravelMode fromId(String? id) {
    return RouteTravelMode.values.firstWhere(
      (m) => m.id == id,
      orElse: () => RouteTravelMode.car,
    );
  }
}

class ParaatRouteResult {
  const ParaatRouteResult({
    required this.points,
    required this.distanceMeters,
    required this.durationSeconds,
    required this.mode,
    required this.fromLabel,
    required this.toLabel,
    required this.isOfflineDirectEstimate,
    required this.createdIso,
  });

  final List<LatLng> points;
  final double distanceMeters;
  final double durationSeconds;
  final RouteTravelMode mode;
  final String fromLabel;
  final String toLabel;
  final bool isOfflineDirectEstimate;
  final String createdIso;

  String get distanceLabel {
    if (distanceMeters >= 1000) {
      final km = (distanceMeters / 1000).toStringAsFixed(1).replaceAll('.', ',');
      return '$km km';
    }
    return '${distanceMeters.round()} m';
  }

  String get durationLabel {
    final totalMin = (durationSeconds / 60).round().clamp(1, 99999);
    if (totalMin < 60) {
      return '$totalMin min';
    }
    final hours = totalMin ~/ 60;
    final rem = totalMin % 60;
    if (rem == 0) return '$hours u';
    return '$hours u $rem min';
  }

  Map<String, dynamic> toJson() => {
        'points': [
          for (final p in points) [p.latitude, p.longitude],
        ],
        'distanceMeters': distanceMeters,
        'durationSeconds': durationSeconds,
        'mode': mode.id,
        'fromLabel': fromLabel,
        'toLabel': toLabel,
        'isOfflineDirectEstimate': isOfflineDirectEstimate,
        'createdIso': createdIso,
      };

  factory ParaatRouteResult.fromJson(Map<String, dynamic> json) {
    final rawPts = json['points'] as List<dynamic>? ?? const [];
    return ParaatRouteResult(
      points: [
        for (final pt in rawPts)
          if (pt is List && pt.length >= 2)
            LatLng((pt[0] as num).toDouble(), (pt[1] as num).toDouble()),
      ],
      distanceMeters: (json['distanceMeters'] as num?)?.toDouble() ?? 0,
      durationSeconds: (json['durationSeconds'] as num?)?.toDouble() ?? 0,
      mode: RouteTravelMode.fromId(json['mode'] as String?),
      fromLabel: json['fromLabel'] as String? ?? 'Start',
      toLabel: json['toLabel'] as String? ?? 'Bestemming',
      isOfflineDirectEstimate:
          json['isOfflineDirectEstimate'] as bool? ?? false,
      createdIso: json['createdIso'] as String? ?? '',
    );
  }
}

class SavedOfflineRoute {
  const SavedOfflineRoute({
    required this.id,
    required this.name,
    required this.route,
  });

  final String id;
  final String name;
  final ParaatRouteResult route;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'route': route.toJson(),
      };

  factory SavedOfflineRoute.fromJson(Map<String, dynamic> json) {
    return SavedOfflineRoute(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? 'Opgeslagen route',
      route: ParaatRouteResult.fromJson(
        json['route'] as Map<String, dynamic>? ?? const {},
      ),
    );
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

  String get sizeLabel {
    if (sizeBytes <= 0) return 'Onbekende grootte';
    final mb = sizeBytes / (1024 * 1024);
    if (mb >= 1024) {
      return '${(mb / 1024).toStringAsFixed(2)} GB';
    }
    return '${mb.toStringAsFixed(1)} MB';
  }

  String get placesSizeLabel {
    if (placesSizeBytes <= 0) return '~1,7 MB';
    return '${(placesSizeBytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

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
