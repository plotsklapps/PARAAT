import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../constants/app_constants.dart';
import '../../data/nl_radio_stations.dart';

class RadioStreamsManifest {
  const RadioStreamsManifest({
    required this.version,
    required this.releasedAt,
    required this.streams,
  });

  final String version;
  final String releasedAt;
  final Map<String, String> streams;

  factory RadioStreamsManifest.fromJson(Map<String, dynamic> json) {
    final rawStreams = json['streams'];
    final map = <String, String>{};
    if (rawStreams is Map) {
      for (final entry in rawStreams.entries) {
        final key = entry.key.toString().trim();
        final value = entry.value.toString().trim();
        if (key.isNotEmpty && value.startsWith('https://')) {
          map[key] = value;
        }
      }
    }
    return RadioStreamsManifest(
      version: json['version'] as String? ?? '',
      releasedAt: json['releasedAt'] as String? ?? '',
      streams: map,
    );
  }
}

class RadioStreamCheckSummary {
  const RadioStreamCheckSummary({
    required this.totalStations,
    required this.reachableStations,
    required this.unreachableNames,
    required this.updatedOverrides,
    this.remoteVersion,
    this.releasedAt,
  });

  final int totalStations;
  final int reachableStations;
  final List<String> unreachableNames;
  final Map<String, String> updatedOverrides;
  final String? remoteVersion;
  final String? releasedAt;
}

/// Haalt kwartaal-updates voor Nederlandse Noodradio stream-URL's op en
/// controleert (zonder data te bufferen) of alle publieke streams bereikbaar zijn.
class RadioStreamUpdateService {
  RadioStreamUpdateService({http.Client? client})
    : _client = client ?? http.Client();

  final http.Client _client;

  static const Duration _timeout = Duration(seconds: 6);

  Future<RadioStreamsManifest> fetchRemoteStreams(String url) async {
    final uri = Uri.tryParse(url.trim());
    if (uri == null || !uri.hasScheme) {
      throw const FormatException('Ongeldige radio-update URL.');
    }
    final resp = await _client
        .get(
          uri,
          headers: const {
            'User-Agent': IkRedMeConstants.userAgent,
            'Accept': 'application/json',
          },
        )
        .timeout(_timeout);
    if (resp.statusCode != 200) {
      throw StateError(
        'Kon radiostreams niet ophalen (code ${resp.statusCode}).',
      );
    }
    final decoded = jsonDecode(utf8.decode(resp.bodyBytes));
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Ongeldige radio-streamgegevens.');
    }
    return RadioStreamsManifest.fromJson(decoded);
  }

  /// Haalt eventuele nieuwe kwartaal-URL's op (als [remoteUrl] gevuld is) en
  /// test vervolgens lichtgewicht of alle 18 Nederlandse zenders bereikbaar zijn.
  Future<RadioStreamCheckSummary> updateAndVerify({
    String remoteUrl = '',
    Map<String, String> currentOverrides = const {},
    void Function(int checked, int total)? onProgress,
  }) async {
    final mergedOverrides = Map<String, String>.from(currentOverrides);
    String? remoteVersion;
    String? releasedAt;

    if (remoteUrl.trim().isNotEmpty) {
      try {
        final remote = await fetchRemoteStreams(remoteUrl);
        if (remote.streams.isNotEmpty) {
          mergedOverrides.addAll(remote.streams);
          remoteVersion = remote.version.isNotEmpty ? remote.version : null;
          releasedAt = remote.releasedAt.isNotEmpty ? remote.releasedAt : null;
        }
      } catch (_) {
        // Blijf doorgaan met de lokale geverifieerde streams als het bestand ontbreekt.
      }
    }

    const stations = IkRedMeRadioStations.all;
    var checked = 0;
    var reachable = 0;
    final unreachableNames = <String>[];

    // Controleer in kleine batches (max 6 tegelijk) en sluit elke verbinding na headers.
    const batchSize = 6;
    for (var i = 0; i < stations.length; i += batchSize) {
      final batch = stations.skip(i).take(batchSize).toList();
      final results = await Future.wait(
        batch.map((station) async {
          final url = mergedOverrides[station.id] ?? station.streamUrl;
          final ok = await _probeStreamHeader(url);
          return (station: station, ok: ok);
        }),
      );
      for (final res in results) {
        checked++;
        if (res.ok) {
          reachable++;
        } else {
          unreachableNames.add(res.station.shortName);
        }
        onProgress?.call(checked, stations.length);
      }
    }

    return RadioStreamCheckSummary(
      totalStations: stations.length,
      reachableStations: reachable,
      unreachableNames: unreachableNames,
      updatedOverrides: mergedOverrides,
      remoteVersion: remoteVersion,
      releasedAt: releasedAt,
    );
  }

  Future<bool> _probeStreamHeader(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return false;
    try {
      final request = http.Request('GET', uri)
        ..headers['User-Agent'] = IkRedMeConstants.userAgent
        ..headers['Icy-MetaData'] = '0';
      final response = await _client.send(request).timeout(_timeout);
      // Sluit de livestream direct na ontvangst van de HTTP-statuscode.
      final sub = response.stream.listen((_) {});
      unawaited(sub.cancel());
      return response.statusCode >= 200 && response.statusCode < 400;
    } catch (_) {
      return false;
    }
  }

  void dispose() {
    _client.close();
  }
}
