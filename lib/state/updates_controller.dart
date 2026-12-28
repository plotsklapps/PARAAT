import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../constants/app_constants.dart';
import '../services/maps/map_download_service.dart';

/// Beheert kwartaalupdates en versies voor de offline kaart van Nederland,
/// noodlocaties en noodradio-zenderstreams.
class UpdatesController extends ChangeNotifier {
  UpdatesController({this.onRadioOverridesChanged});

  static const _prefMapManifestUrl = 'paraat_map_manifest_url_v1';
  static const _prefDownloadedMapVersion = 'paraat_downloaded_map_version_v1';
  static const _prefDownloadedMapDate = 'paraat_downloaded_map_date_v1';
  static const _prefDownloadedPlacesVersion =
      'paraat_downloaded_places_version_v1';
  static const _prefDownloadedPlacesDate = 'paraat_downloaded_places_date_v1';
  static const _prefRadioStreamsVersion = 'paraat_radio_streams_version_v1';
  static const _prefRadioStreamsDate = 'paraat_radio_streams_date_v1';
  static const _prefRadioStreamOverrides = 'paraat_radio_stream_overrides_v1';

  final void Function(Map<String, String> overrides)? onRadioOverridesChanged;
  SharedPreferences? _prefs;

  String _mapManifestUrl = ParaatConstants.defaultMapManifestUrl;
  String? _downloadedMapVersion;
  String? _downloadedMapDateIso;
  String? _downloadedPlacesVersion;
  String? _downloadedPlacesDateIso;
  String? _radioStreamsVersion;
  String? _radioStreamsDateIso;
  Map<String, String> _radioStreamOverrides = const <String, String>{};
  bool _hasPendingUpdates = false;
  int _pendingUpdatesCount = 0;
  String? _pendingUpdatesSummary;
  int _mapReloadRevision = 0;

  String get mapManifestUrl => _mapManifestUrl;
  String? get downloadedMapVersion => _downloadedMapVersion;
  DateTime? get downloadedMapDate =>
      _parseReleaseDate(_downloadedMapDateIso) ??
      _parseReleaseDate(_downloadedMapVersion);
  String? get downloadedPlacesVersion => _downloadedPlacesVersion;
  DateTime? get downloadedPlacesDate =>
      _parseReleaseDate(_downloadedPlacesDateIso) ??
      _parseReleaseDate(_downloadedPlacesVersion);
  String? get radioStreamsVersion => _radioStreamsVersion;
  DateTime? get radioStreamsDate =>
      _parseReleaseDate(_radioStreamsDateIso) ??
      _parseReleaseDate(_radioStreamsVersion);
  Map<String, String> get radioStreamOverrides => _radioStreamOverrides;
  bool get hasPendingUpdates => _hasPendingUpdates;
  int get pendingUpdatesCount => _pendingUpdatesCount;
  String? get pendingUpdatesSummary => _pendingUpdatesSummary;
  int get mapReloadRevision => _mapReloadRevision;

  static DateTime? _parseReleaseDate(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    final normalized = raw.trim().replaceAll('.', '-');
    return DateTime.tryParse(normalized);
  }

  void loadFromPrefs(SharedPreferences prefs) {
    _prefs = prefs;
    _mapManifestUrl =
        prefs.getString(_prefMapManifestUrl) ??
        ParaatConstants.defaultMapManifestUrl;
    _downloadedMapVersion = prefs.getString(_prefDownloadedMapVersion);
    _downloadedMapDateIso = prefs.getString(_prefDownloadedMapDate);
    _downloadedPlacesVersion = prefs.getString(_prefDownloadedPlacesVersion);
    _downloadedPlacesDateIso = prefs.getString(_prefDownloadedPlacesDate);
    _radioStreamsVersion = prefs.getString(_prefRadioStreamsVersion);
    _radioStreamsDateIso = prefs.getString(_prefRadioStreamsDate);

    final rawOverrides = prefs.getString(_prefRadioStreamOverrides);
    if (rawOverrides != null && rawOverrides.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawOverrides);
        if (decoded is Map) {
          _radioStreamOverrides = Map<String, String>.unmodifiable({
            for (final entry in decoded.entries)
              entry.key.toString(): entry.value.toString(),
          });
        }
      } catch (_) {}
    }
    onRadioOverridesChanged?.call(_radioStreamOverrides);
    notifyListeners();
  }

  Future<void> setMapManifestUrl(String url) async {
    _mapManifestUrl = url.trim();
    notifyListeners();
    final prefs = _prefs ??= await SharedPreferences.getInstance();
    await prefs.setString(_prefMapManifestUrl, _mapManifestUrl);
  }

  Future<void> setDownloadedMapVersion(
    String? version, {
    String? releasedAt,
  }) async {
    _downloadedMapVersion = version;
    _downloadedMapDateIso = version == null
        ? null
        : (releasedAt != null && releasedAt.trim().isNotEmpty
              ? releasedAt.trim()
              : DateTime.now().toIso8601String());
    _mapReloadRevision++;
    notifyListeners();

    final prefs = _prefs ??= await SharedPreferences.getInstance();
    if (version == null) {
      await prefs.remove(_prefDownloadedMapVersion);
      await prefs.remove(_prefDownloadedMapDate);
    } else {
      await prefs.setString(_prefDownloadedMapVersion, version);
      await prefs.setString(_prefDownloadedMapDate, _downloadedMapDateIso!);
    }
  }

  Future<void> setDownloadedPlacesVersion(
    String version, {
    String? releasedAt,
  }) async {
    _downloadedPlacesVersion = version;
    _downloadedPlacesDateIso =
        (releasedAt != null && releasedAt.trim().isNotEmpty)
        ? releasedAt.trim()
        : DateTime.now().toIso8601String();
    notifyListeners();

    final prefs = _prefs ??= await SharedPreferences.getInstance();
    await prefs.setString(_prefDownloadedPlacesVersion, version);
    await prefs.setString(_prefDownloadedPlacesDate, _downloadedPlacesDateIso!);
  }

  Future<void> applyRadioStreamUpdate({
    required Map<String, String> overrides,
    String? version,
    String? releasedAt,
  }) async {
    _radioStreamOverrides = Map<String, String>.unmodifiable(overrides);
    onRadioOverridesChanged?.call(_radioStreamOverrides);
    if (version != null && version.trim().isNotEmpty) {
      _radioStreamsVersion = version.trim();
    }
    _radioStreamsDateIso = (releasedAt != null && releasedAt.trim().isNotEmpty)
        ? releasedAt.trim()
        : DateTime.now().toIso8601String();
    notifyListeners();

    final prefs = _prefs ??= await SharedPreferences.getInstance();
    await prefs.setString(
      _prefRadioStreamOverrides,
      jsonEncode(_radioStreamOverrides),
    );
    if (_radioStreamsVersion != null) {
      await prefs.setString(_prefRadioStreamsVersion, _radioStreamsVersion!);
    }
    await prefs.setString(_prefRadioStreamsDate, _radioStreamsDateIso!);
  }

  void setHasPendingUpdates(bool value) {
    setPendingStatus(
      count: value ? (_pendingUpdatesCount > 0 ? _pendingUpdatesCount : 1) : 0,
      summary: value ? _pendingUpdatesSummary : null,
    );
  }

  void setPendingStatus({required int count, String? summary}) {
    final has = count > 0;
    if (_hasPendingUpdates == has &&
        _pendingUpdatesCount == count &&
        _pendingUpdatesSummary == summary) {
      return;
    }
    _hasPendingUpdates = has;
    _pendingUpdatesCount = count;
    _pendingUpdatesSummary = summary;
    notifyListeners();
  }

  /// Voert 1 lichte achtergrondcheck uit om direct op de starttegel en in het
  /// zijmenu aan te geven of een kwartaalupdate of offline kaart klaarstaat.
  Future<void> checkInBackground({MapDownloadService? mapService}) async {
    final owns = mapService == null;
    final service = mapService ?? MapDownloadService();
    try {
      final localMap = await service.getLocalStatus();
      final missingReasons = <String>[];

      if (service.supportsLocalDownload && !localMap.exists) {
        missingReasons.add('offline kaart');
      }

      final now = DateTime.now();
      final lastRadio = radioStreamsDate;
      if (lastRadio == null ||
          now.difference(lastRadio) > const Duration(days: 90)) {
        missingReasons.add('noodradio-zenders');
      }

      try {
        final remote = await service.fetchManifest(_mapManifestUrl);
        if (service.supportsLocalDownload &&
            localMap.exists &&
            _downloadedMapVersion != remote.version) {
          missingReasons.add('kwartaalupdate kaart');
        }
        if (service.supportsLocalDownload &&
            remote.placesUrl.isNotEmpty &&
            _downloadedPlacesVersion != remote.version) {
          missingReasons.add('noodlocaties');
        }
        if (remote.radioStreamsUrl.isNotEmpty &&
            _radioStreamsVersion != remote.version &&
            !missingReasons.contains('noodradio-zenders')) {
          missingReasons.add('noodradio-zenders');
        }
      } catch (_) {
        // Offline: toon alsnog lokale ontbrekende updates (zoals ontbrekende kaart).
      }

      setPendingStatus(
        count: missingReasons.length,
        summary: missingReasons.isEmpty ? null : missingReasons.join(', '),
      );
    } catch (_) {
      // Negeer stil in test- of niet-ondersteunde omgevingen.
    } finally {
      if (owns) service.dispose();
    }
  }
}
