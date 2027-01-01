import 'dart:convert';

import 'package:latlong2/latlong.dart' show LatLng;

import '../../models/nl_alert.dart';

/// Parset de publieke NL-Alert JSON-feed (`api.public-warning.app`).
abstract final class NlAlertParser {
  static List<NlAlertItem> parseJson(String rawJson) {
    final decoded = jsonDecode(rawJson);
    final list = decoded is Map<String, dynamic>
        ? (decoded['data'] as List<dynamic>? ?? const [])
        : (decoded is List<dynamic> ? decoded : const []);

    final items = <NlAlertItem>[];
    for (final entry in list) {
      if (entry is! Map<String, dynamic>) continue;
      final message = (entry['message'] as String? ?? '').trim();
      if (message.isEmpty) continue;
      final id =
          (entry['id'] as String?) ??
          '${entry['start_at']}_${message.hashCode}';
      final type = (entry['type'] as String? ?? 'alert').trim();
      final startAt = entry['start_at'] as String?;
      final stopAt = entry['stop_at'] as String?;
      final polygon = _parsePolygon(entry['area']);
      items.add(
        NlAlertItem(
          id: id,
          message: message,
          type: type,
          startAtIso: startAt,
          stopAtIso: stopAt,
          polygon: polygon,
        ),
      );
    }
    return items.take(20).toList(growable: false);
  }

  static List<LatLng> _parsePolygon(Object? rawArea) {
    final candidates = <String>[];
    if (rawArea is List) {
      for (final item in rawArea) {
        if (item is String && item.trim().isNotEmpty) {
          candidates.add(item);
        }
      }
    } else if (rawArea is String && rawArea.trim().isNotEmpty) {
      candidates.add(rawArea);
    }
    if (candidates.isEmpty) return const [];

    final points = <LatLng>[];
    for (final token in candidates.first.trim().split(RegExp(r'\s+'))) {
      final parts = token.split(',');
      if (parts.length < 2) continue;
      final lat = double.tryParse(parts[0]);
      final lng = double.tryParse(parts[1]);
      if (lat != null &&
          lng != null &&
          lat >= 49.0 &&
          lat <= 55.0 &&
          lng >= 2.0 &&
          lng <= 8.5) {
        points.add(LatLng(lat, lng));
      }
    }
    return points;
  }
}
