import 'dart:math' as math;

import 'package:latlong2/latlong.dart' show LatLng;

class NlAlertItem {
  const NlAlertItem({
    required this.id,
    required this.message,
    required this.type,
    this.startAtIso,
    this.stopAtIso,
    this.polygon = const [],
  });

  final String id;
  final String message;
  final String type;
  final String? startAtIso;
  final String? stopAtIso;
  final List<LatLng> polygon;

  DateTime? get startAt =>
      startAtIso == null ? null : DateTime.tryParse(startAtIso!);

  DateTime? get stopAt =>
      stopAtIso == null ? null : DateTime.tryParse(stopAtIso!);

  /// Retourneert het Nederlandse gedeelte van het NL-Alert bericht (vóór `***`).
  String get dutchMessage {
    final idx = message.indexOf('***');
    final raw = idx > 0 ? message.substring(0, idx) : message;
    return raw.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  bool get isTestMessage {
    final lower = message.toLowerCase();
    return type.toLowerCase() == 'test' ||
        lower.contains('controlebericht') ||
        lower.contains('testbericht');
  }

  bool get isEndMessage {
    final lower = dutchMessage.toLowerCase();
    return lower.startsWith('eindbericht') ||
        lower.contains('eindbericht:') ||
        lower.contains('weer veilig');
  }

  /// Groepeert alle bijbehorende NL-Alerts van hetzelfde incident (beginbericht,
  /// tussenberichten/updates en eindbericht) in chronologische volgorde.
  static List<NlAlertItem> buildIncidentThread(
    NlAlertItem target,
    List<NlAlertItem> allAlerts,
  ) {
    if (target.isTestMessage || allAlerts.isEmpty) {
      return [target];
    }

    final candidates = <NlAlertItem>[
      target,
      for (final a in allAlerts)
        if (a.id != target.id && !a.isTestMessage) a,
    ];

    final visited = <String>{target.id};
    final queue = <NlAlertItem>[target];
    final thread = <NlAlertItem>[target];

    while (queue.isNotEmpty) {
      final current = queue.removeAt(0);
      final currentCenter = current.centerPoint;
      final currentStart = current.startAt?.toUtc();

      for (final other in candidates) {
        if (visited.contains(other.id)) continue;
        final otherCenter = other.centerPoint;
        final otherStart = other.startAt?.toUtc();
        if (currentCenter == null ||
            otherCenter == null ||
            currentStart == null ||
            otherStart == null) {
          continue;
        }

        final hoursApart = currentStart.difference(otherStart).abs().inHours;
        if (hoursApart > 36) continue;

        final sameArea =
            current.isNearPoint(
              otherCenter.latitude,
              otherCenter.longitude,
              radiusKm: 15,
            ) ||
            other.isNearPoint(
              currentCenter.latitude,
              currentCenter.longitude,
              radiusKm: 15,
            );
        if (!sameArea) continue;

        visited.add(other.id);
        thread.add(other);
        queue.add(other);
      }
    }

    thread.sort((a, b) {
      final aTime = a.startAt?.millisecondsSinceEpoch ?? 0;
      final bTime = b.startAt?.millisecondsSinceEpoch ?? 0;
      return aTime.compareTo(bTime);
    });
    return thread;
  }

  /// Geeft aan of het NL-Alert op [now] actief is.
  bool isActiveAt(DateTime now) {
    final start = startAt?.toUtc();
    final stop = stopAt?.toUtc();
    final utcNow = now.toUtc();
    if (start == null) return false;
    if (utcNow.isBefore(start.subtract(const Duration(minutes: 2)))) {
      return false;
    }
    if (stop != null) {
      return utcNow.isBefore(stop);
    }
    return utcNow.difference(start) < const Duration(hours: 6);
  }

  LatLng? get centerPoint {
    if (polygon.isEmpty) return null;
    var sumLat = 0.0;
    var sumLng = 0.0;
    for (final p in polygon) {
      sumLat += p.latitude;
      sumLng += p.longitude;
    }
    return LatLng(sumLat / polygon.length, sumLng / polygon.length);
  }

  /// Controleert of een GPS-positie binnen of dichtbij (standaard 25 km) het
  /// NL-Alert gevarengebied valt.
  bool isNearPoint(double lat, double lng, {double radiusKm = 25}) {
    if (polygon.isEmpty) return false;
    final cosLat = math.cos(lat * math.pi / 180.0);
    for (final p in polygon) {
      final dLatKm = (p.latitude - lat) * 111.32;
      final dLngKm = (p.longitude - lng) * 111.32 * cosLat;
      if (dLatKm * dLatKm + dLngKm * dLngKm <= radiusKm * radiusKm) {
        return true;
      }
    }
    return false;
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'message': message,
    'type': type,
    'startAtIso': startAtIso,
    'stopAtIso': stopAtIso,
    'polygon': [
      for (final p in polygon) [p.latitude, p.longitude],
    ],
  };

  factory NlAlertItem.fromJson(Map<String, dynamic> json) {
    final rawPoly = json['polygon'] as List<dynamic>? ?? const [];
    final poly = <LatLng>[];
    for (final pt in rawPoly) {
      if (pt is List && pt.length >= 2) {
        final lat = (pt[0] as num?)?.toDouble();
        final lng = (pt[1] as num?)?.toDouble();
        if (lat != null && lng != null) {
          poly.add(LatLng(lat, lng));
        }
      }
    }
    return NlAlertItem(
      id: json['id'] as String? ?? '',
      message: json['message'] as String? ?? '',
      type: json['type'] as String? ?? 'alert',
      startAtIso: json['startAtIso'] as String?,
      stopAtIso: json['stopAtIso'] as String?,
      polygon: poly,
    );
  }
}
