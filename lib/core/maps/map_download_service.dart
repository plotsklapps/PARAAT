import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/routing_models.dart';
import '../storage/random_access_source.dart';
import 'map_download_service_io.dart'
    if (dart.library.js_interop) 'map_download_service_web.dart' as impl;

class DownloadedMapStatus {
  const DownloadedMapStatus({
    required this.exists,
    this.sizeBytes = 0,
    this.localPath,
  });

  final bool exists;
  final int sizeBytes;
  final String? localPath;

  String get sizeLabel {
    if (!exists || sizeBytes <= 0) return 'Niet gedownload';
    final mb = sizeBytes / (1024 * 1024);
    if (mb >= 1024) {
      return '${(mb / 1024).toStringAsFixed(2)} GB';
    }
    return '${mb.toStringAsFixed(1)} MB';
  }
}

/// Beheert het op verzoek controleren, downloaden en lokaal openen van
/// een volledige Nederland PMTiles-kaart vanaf GitHub Releases.
class MapDownloadService {
  MapDownloadService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  static const Duration _manifestTimeout = Duration(seconds: 10);

  bool get supportsLocalDownload => impl.supportsLocalDownload;

  Future<DownloadedMapStatus> getLocalStatus() => impl.getLocalStatus();

  Future<RandomAccessByteSource?> openLocalDownloadedMap() =>
      impl.openLocalDownloadedMap();

  Future<void> deleteDownloadedMap() => impl.deleteDownloadedMap();

  Future<String?> readDownloadedPlacesText() => impl.readDownloadedPlacesText();

  Future<int> downloadPlaces(String placesUrl) =>
      impl.downloadPlaces(_client, placesUrl);

  /// Haalt `maps_manifest.json` op vanaf de geconfigureerde GitHub Release URL.
  Future<MapReleaseManifest> fetchManifest(String manifestUrl) async {
    final uri = Uri.tryParse(manifestUrl.trim());
    if (uri == null || !uri.hasScheme) {
      throw const FormatException('Ongeldige manifest-URL.');
    }
    final resp = await _client
        .get(
          uri,
          headers: const {
            'User-Agent': 'PARAAT-Nederland/1.2',
            'Accept': 'application/json',
          },
        )
        .timeout(_manifestTimeout);

    if (resp.statusCode != 200) {
      throw StateError(
        'Kon kaartmanifest niet ophalen (HTTP ${resp.statusCode}). '
        'Controleer of je GitHub Release openbaar is en maps_manifest.json bevat.',
      );
    }

    final decoded = jsonDecode(utf8.decode(resp.bodyBytes));
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Ongeldige JSON in maps_manifest.json.');
    }
    final manifest = MapReleaseManifest.fromJson(decoded);
    if (manifest.pmtilesUrl.isEmpty) {
      throw const FormatException('pmtilesUrl ontbreekt in maps_manifest.json.');
    }
    return manifest;
  }

  /// Downloadt het `nederland.pmtiles` bestand atomisch met voortgangsbalk en PMTiles v3 headercheck.
  Future<DownloadedMapStatus> downloadMap(
    MapReleaseManifest manifest, {
    required void Function(double progress, int receivedBytes, int totalBytes)
        onProgress,
  }) {
    return impl.downloadMap(
      _client,
      manifest,
      onProgress: onProgress,
    );
  }

  void dispose() {
    _client.close();
  }
}
