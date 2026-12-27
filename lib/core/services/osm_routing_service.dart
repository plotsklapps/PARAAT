import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

import '../models/paraat_models.dart';
import '../models/routing_models.dart';

/// OpenStreetMap A-naar-B routeberekening (Auto, Fiets, Lopen via OSRM)
/// en Nederlandse adreszoeker (Nominatim), met automatische offline fallback.
class OsmRoutingService {
  OsmRoutingService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;
  static const Distance _geodesic = Distance();
  static const Duration _timeout = Duration(seconds: 10);
  static const Map<String, String> _headers = {
    'User-Agent': 'PARAAT-Nederland/1.2 (offline emergency app)',
    'Accept': 'application/json',
  };

  Future<ParaatRouteResult> calculateRoute({
    required LatLng from,
    required LatLng to,
    required RouteTravelMode mode,
    required String fromLabel,
    required String toLabel,
  }) async {
    final uri = Uri.parse(
      'https://routing.openstreetmap.de/${mode.osrmService}/route/v1/driving/'
      '${from.longitude},${from.latitude};${to.longitude},${to.latitude}'
      '?overview=simplified&geometries=geojson',
    );

    try {
      final resp = await _client.get(uri, headers: _headers).timeout(_timeout);
      if (resp.statusCode == 200 && resp.bodyBytes.isNotEmpty) {
        final parsed = parseOsrmGeoJson(
          utf8.decode(resp.bodyBytes),
          mode: mode,
          fromLabel: fromLabel,
          toLabel: toLabel,
        );
        if (parsed != null) return parsed;
      }
    } catch (_) {
      // Val naadloos terug op offline hemelsbrede berekening.
    }

    return buildOfflineDirectRoute(
      from: from,
      to: to,
      mode: mode,
      fromLabel: fromLabel,
      toLabel: toLabel,
    );
  }

  /// Offline fallback wanneer er geen internet beschikbaar is:
  /// berekent directe koerslijn + realistische afstands- en tijdschatting.
  static ParaatRouteResult buildOfflineDirectRoute({
    required LatLng from,
    required LatLng to,
    required RouteTravelMode mode,
    required String fromLabel,
    required String toLabel,
  }) {
    final directMeters = _geodesic.as(LengthUnit.Meter, from, to);
    // Praktische omwegfactor t.o.v. hemelsbreed in Nederland (ca. 1.2x).
    final estimatedRoadMeters = directMeters * 1.2;
    final metersPerSecond = mode.offlineSpeedKmh * 1000.0 / 3600.0;
    final estimatedSeconds = estimatedRoadMeters / metersPerSecond;

    return ParaatRouteResult(
      points: [from, to],
      distanceMeters: directMeters,
      durationSeconds: estimatedSeconds,
      mode: mode,
      fromLabel: fromLabel,
      toLabel: toLabel,
      isOfflineDirectEstimate: true,
      createdIso: DateTime.now().toIso8601String(),
    );
  }

  static ParaatRouteResult? parseOsrmGeoJson(
    String jsonString, {
    required RouteTravelMode mode,
    required String fromLabel,
    required String toLabel,
  }) {
    final decoded = jsonDecode(jsonString);
    if (decoded is! Map<String, dynamic>) return null;
    if (decoded['code'] != 'Ok') return null;

    final routes = decoded['routes'] as List<dynamic>?;
    if (routes == null || routes.isEmpty) return null;

    final first = routes.first as Map<String, dynamic>;
    final distance = (first['distance'] as num?)?.toDouble() ?? 0;
    final duration = (first['duration'] as num?)?.toDouble() ?? 0;
    final geometry = first['geometry'] as Map<String, dynamic>?;
    final coords = geometry?['coordinates'] as List<dynamic>? ?? const [];

    final pts = <LatLng>[];
    for (final c in coords) {
      if (c is List && c.length >= 2) {
        // GeoJSON gebruikt [lng, lat]
        pts.add(LatLng((c[1] as num).toDouble(), (c[0] as num).toDouble()));
      }
    }
    if (pts.length < 2) return null;

    return ParaatRouteResult(
      points: pts,
      distanceMeters: distance,
      durationSeconds: duration,
      mode: mode,
      fromLabel: fromLabel,
      toLabel: toLabel,
      isOfflineDirectEstimate: false,
      createdIso: DateTime.now().toIso8601String(),
    );
  }

  /// Online Nederlandse adres- en plaatszoeker via OpenStreetMap Nominatim (beperkt tot NL).
  Future<List<ParaatPlace>> searchNetherlandsOnline(String query) async {
    final trimmed = query.trim();
    if (trimmed.length < 3) return const [];

    final uri = Uri.https(
      'nominatim.openstreetmap.org',
      '/search',
      {
        'format': 'json',
        'countrycodes': 'nl',
        'limit': '6',
        'accept-language': 'nl',
        'q': trimmed,
      },
    );

    try {
      final resp = await _client.get(uri, headers: _headers).timeout(_timeout);
      if (resp.statusCode == 200 && resp.bodyBytes.isNotEmpty) {
        return parseNominatimJson(utf8.decode(resp.bodyBytes));
      }
    } catch (_) {
      // Offline: gebruiker krijgt altijd de lokale NL-index te zien.
    }
    return const [];
  }

  static List<ParaatPlace> parseNominatimJson(String jsonString) {
    final decoded = jsonDecode(jsonString);
    if (decoded is! List) return const [];

    final results = <ParaatPlace>[];
    for (final item in decoded) {
      if (item is! Map<String, dynamic>) continue;
      final lat = double.tryParse('${item['lat']}');
      final lng = double.tryParse('${item['lon']}');
      if (lat == null || lng == null) continue;

      final display = (item['display_name'] as String? ?? '').trim();
      final shortName = (item['name'] as String? ?? '').trim();
      final parts = display
          .split(',')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();

      final title = shortName.isNotEmpty
          ? shortName
          : (parts.isNotEmpty ? parts.first : 'Locatie in Nederland');
      final region = parts.length >= 2
          ? parts.skip(1).take(2).join(', ')
          : 'Nederland';

      results.add(
        ParaatPlace(
          name: title,
          region: region,
          country: 'Nederland',
          kind: (item['type'] as String? ?? 'adres'),
          lat: lat,
          lng: lng,
        ),
      );
    }
    return results;
  }

  void dispose() {
    _client.close();
  }
}
