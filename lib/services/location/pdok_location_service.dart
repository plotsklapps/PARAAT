import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

import '../../constants/app_constants.dart';
import '../../models/ikredme_place.dart';
import '../../models/routing_models.dart';

/// Nederlandse adreszoeker via PDOK Locatieserver (Kadaster / BZK) en
/// A-naar-B routeberekening (Auto, Fiets, Lopen) via OpenRouteService (HeiGIT)
/// met automatische 100% offline terugval (hemelsbreed + kompasrichting + reistijd).
class PdokLocationService {
  PdokLocationService({http.Client? client, String? orsApiKey})
    : _client = client ?? http.Client(),
      _orsApiKey = orsApiKey ?? IkRedMeConstants.orsApiKey;

  final http.Client _client;
  final String _orsApiKey;
  final Map<String, IkRedMeDistanceEstimate> _routeCache = {};

  static const Distance _geodesic = Distance();
  static const Duration _timeout = Duration(seconds: 10);
  static const Map<String, String> _pdokHeaders = {
    'User-Agent': IkRedMeConstants.userAgent,
    'Accept': 'application/json',
  };

  /// Berekent de echte route over wegen/fietspaden/voetpaden via OpenRouteService
  /// (`api.heigit.org`, hard-capped op 2.000/dag). Valt bij offline status, fouten
  /// of daglimiet (HTTP 429) automatisch terug op de offline berekening.
  Future<IkRedMeDistanceEstimate> calculateRoute({
    required LatLng from,
    required LatLng to,
    required RouteTravelMode mode,
    required String fromLabel,
    required String toLabel,
    bool allowOnline = true,
  }) async {
    final cacheKey =
        '${mode.id}|${from.latitude.toStringAsFixed(4)},${from.longitude.toStringAsFixed(4)}'
        '|${to.latitude.toStringAsFixed(4)},${to.longitude.toStringAsFixed(4)}';
    final cached = _routeCache[cacheKey];
    if (cached != null) {
      return IkRedMeDistanceEstimate(
        points: cached.points,
        directMeters: cached.directMeters,
        estimatedRoadMeters: cached.estimatedRoadMeters,
        durationSeconds: cached.durationSeconds,
        bearingDegrees: cached.bearingDegrees,
        mode: mode,
        fromLabel: fromLabel,
        toLabel: toLabel,
        isOfflineFallback: cached.isOfflineFallback,
        steps: cached.steps,
      );
    }

    if (allowOnline && _orsApiKey.isNotEmpty) {
      final uri = Uri.parse(
        '${IkRedMeConstants.orsDirectionsBaseUrl}/${mode.orsProfile}/geojson',
      );
      try {
        final resp = await _client
            .post(
              uri,
              headers: {
                'Authorization': _orsApiKey,
                'Content-Type': 'application/json',
                'Accept': 'application/geo+json, application/json',
                'User-Agent': IkRedMeConstants.userAgent,
              },
              body: jsonEncode({
                'coordinates': [
                  [from.longitude, from.latitude],
                  [to.longitude, to.latitude],
                ],
                'instructions': true,
                'language': 'nl',
              }),
            )
            .timeout(_timeout);

        if (resp.statusCode == 200 && resp.bodyBytes.isNotEmpty) {
          final parsed = parseOrsGeoJson(
            utf8.decode(resp.bodyBytes),
            from: from,
            to: to,
            mode: mode,
            fromLabel: fromLabel,
            toLabel: toLabel,
          );
          if (parsed != null) {
            if (_routeCache.length >= 40) {
              _routeCache.remove(_routeCache.keys.first);
            }
            _routeCache[cacheKey] = parsed;
            return parsed;
          }
        }
      } catch (_) {
        // Offline, timeout of limiet bereikt: val naadloos terug op offline schatting.
      }
    }

    return calculateOfflineEstimate(
      from: from,
      to: to,
      mode: mode,
      fromLabel: fromLabel,
      toLabel: toLabel,
    );
  }

  /// Parset een OpenRouteService v2 GeoJSON directions-respons naar een `IkRedMeDistanceEstimate`.
  static IkRedMeDistanceEstimate? parseOrsGeoJson(
    String jsonString, {
    required LatLng from,
    required LatLng to,
    required RouteTravelMode mode,
    required String fromLabel,
    required String toLabel,
  }) {
    final decoded = jsonDecode(jsonString);
    if (decoded is! Map<String, dynamic>) return null;

    final features = decoded['features'];
    if (features is! List || features.isEmpty) return null;

    final first = features.first;
    if (first is! Map<String, dynamic>) return null;

    final geometry = first['geometry'];
    if (geometry is! Map<String, dynamic>) return null;

    final coords = geometry['coordinates'];
    if (coords is! List || coords.length < 2) return null;

    final points = <LatLng>[];
    for (final c in coords) {
      if (c is List && c.length >= 2) {
        points.add(LatLng((c[1] as num).toDouble(), (c[0] as num).toDouble()));
      }
    }
    if (points.length < 2) return null;

    final properties = first['properties'];
    final summary = properties is Map<String, dynamic>
        ? properties['summary'] as Map<String, dynamic>?
        : null;

    final steps = <IkRedMeRouteStep>[];
    if (properties is Map<String, dynamic>) {
      final segments = properties['segments'];
      if (segments is List) {
        for (final seg in segments) {
          if (seg is! Map<String, dynamic>) continue;
          final rawSteps = seg['steps'];
          if (rawSteps is! List) continue;
          for (final raw in rawSteps) {
            if (raw is! Map<String, dynamic>) continue;
            final instruction = (raw['instruction'] as String? ?? '').trim();
            if (instruction.isEmpty) continue;
            final roadName = (raw['name'] as String? ?? '').trim();
            steps.add(
              IkRedMeRouteStep(
                instruction: instruction,
                roadName: roadName == '-' ? '' : roadName,
                distanceMeters: (raw['distance'] as num?)?.toDouble() ?? 0,
                durationSeconds: (raw['duration'] as num?)?.toDouble() ?? 0,
                type: (raw['type'] as num?)?.toInt() ?? 6,
              ),
            );
          }
        }
      }
    }

    final directMeters = _geodesic.as(LengthUnit.Meter, from, to);
    final roadMeters =
        (summary?['distance'] as num?)?.toDouble() ?? (directMeters * 1.2);
    final durationSeconds =
        (summary?['duration'] as num?)?.toDouble() ??
        (roadMeters / (mode.offlineSpeedKmh * 1000.0 / 3600.0));
    final bearing = _geodesic.bearing(from, to);

    return IkRedMeDistanceEstimate(
      points: points,
      directMeters: directMeters,
      estimatedRoadMeters: roadMeters,
      durationSeconds: durationSeconds,
      bearingDegrees: bearing,
      mode: mode,
      fromLabel: fromLabel,
      toLabel: toLabel,
      isOfflineFallback: false,
      steps: steps,
    );
  }

  /// Berekent direct en volledig offline de hemelsbrede afstand, geschatte
  /// weglengte (~1,2x in Nederland), reistijd en windrichting tussen A en B.
  static IkRedMeDistanceEstimate calculateOfflineEstimate({
    required LatLng from,
    required LatLng to,
    required RouteTravelMode mode,
    required String fromLabel,
    required String toLabel,
  }) {
    final directMeters = _geodesic.as(LengthUnit.Meter, from, to);
    final estimatedRoadMeters = directMeters * 1.2;
    final metersPerSecond = mode.offlineSpeedKmh * 1000.0 / 3600.0;
    final estimatedSeconds = estimatedRoadMeters / metersPerSecond;
    final bearing = _geodesic.bearing(from, to);

    return IkRedMeDistanceEstimate(
      points: [from, to],
      directMeters: directMeters,
      estimatedRoadMeters: estimatedRoadMeters,
      durationSeconds: estimatedSeconds,
      bearingDegrees: bearing,
      mode: mode,
      fromLabel: fromLabel,
      toLabel: toLabel,
      isOfflineFallback: true,
    );
  }

  /// Online Nederlandse adres-, straat-, postcode- en plaatszoeker via PDOK Locatieserver v3.1.
  Future<List<IkRedMePlace>> searchNetherlandsOnline(String query) async {
    final trimmed = query.trim();
    if (trimmed.length < 3) return const [];

    final uri = Uri.https(
      'api.pdok.nl',
      '/bzk/locatieserver/search/v3_1/free',
      {'q': trimmed, 'rows': '6'},
    );

    try {
      final resp = await _client
          .get(uri, headers: _pdokHeaders)
          .timeout(_timeout);
      if (resp.statusCode == 200 && resp.bodyBytes.isNotEmpty) {
        return parsePdokLocatieserverJson(utf8.decode(resp.bodyBytes));
      }
    } catch (_) {
      // Offline: gebruiker krijgt altijd de lokale NL-index te zien.
    }
    return const [];
  }

  static final RegExp _pointRegex = RegExp(
    r'POINT\(\s*([+-]?\d+(?:\.\d+)?)\s+([+-]?\d+(?:\.\d+)?)\s*\)',
  );

  static List<IkRedMePlace> parsePdokLocatieserverJson(String jsonString) {
    final decoded = jsonDecode(jsonString);
    if (decoded is! Map<String, dynamic>) return const [];

    final response = decoded['response'];
    if (response is! Map<String, dynamic>) return const [];

    final docs = response['docs'];
    if (docs is! List) return const [];

    final results = <IkRedMePlace>[];
    for (final item in docs) {
      if (item is! Map<String, dynamic>) continue;
      final centroide = item['centroide_ll'] as String?;
      if (centroide == null) continue;

      final match = _pointRegex.firstMatch(centroide);
      if (match == null) continue;

      final lng = double.tryParse(match.group(1)!);
      final lat = double.tryParse(match.group(2)!);
      if (lat == null || lng == null) continue;

      final displayName = (item['weergavenaam'] as String? ?? '').trim();
      final city = (item['woonplaatsnaam'] as String? ?? '').trim();
      final province = (item['provincienaam'] as String? ?? '').trim();
      final rawType = (item['type'] as String? ?? 'adres').trim().toLowerCase();

      final title = displayName.isNotEmpty
          ? displayName
          : (city.isNotEmpty ? city : 'Locatie in Nederland');
      final region = [
        city,
        province,
      ].where((s) => s.isNotEmpty).toSet().join(', ');

      results.add(
        IkRedMePlace(
          name: title,
          region: region.isNotEmpty ? region : 'Nederland',
          country: 'Nederland',
          kind: rawType == 'woonplaats' ? 'stad' : rawType,
          lat: lat,
          lng: lng,
        ),
      );
    }
    return results;
  }

  void dispose() {
    _routeCache.clear();
    _client.close();
  }
}
