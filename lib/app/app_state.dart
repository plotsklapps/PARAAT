import 'dart:async';
import 'dart:convert';

import 'package:geolocator/geolocator.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/constants/app_constants.dart';
import '../core/data/nl_provinces.dart';
import '../core/data/nl_radio_stations.dart';
import '../core/maps/map_download_service.dart';
import '../core/models/noodplan_model.dart';
import '../core/models/paraat_models.dart';
import '../core/services/emergency_radio_controller.dart';
import '../core/services/live_gov_service.dart';
import '../core/storage/demo_storage_source.dart';
import '../core/storage/paraat_storage.dart';
import '../core/storage/platform_storage.dart';

class ParaatAppState extends ChangeNotifier {
  ParaatAppState({
    LiveGovService? liveService,
    RadioAudioBackend? radioBackend,
    ParaatStorageSource? initialStorage,
    this.autoFetchLive = true,
  }) : _liveService = liveService ?? LiveGovService(),
       _storage = initialStorage ?? DemoStorageSource() {
    _radio = EmergencyRadioController(
      backend: radioBackend,
      onSaveFavorites: _persistRadioFavorites,
    );
  }

  static const _prefThemeMode = 'paraat_theme_mode';
  static const _prefStickPath = 'paraat_stick_path';
  static const _prefChecklist = 'paraat_checklist_done';
  static const _prefNoodplan = 'paraat_noodplan_v1';
  static const _prefLiveCache = 'paraat_live_cache_v1';
  static const _prefMapManifestUrl = 'paraat_map_manifest_url_v1';
  static const _prefDownloadedMapVersion = 'paraat_downloaded_map_version_v1';
  static const _prefDownloadedMapDate = 'paraat_downloaded_map_date_v1';
  static const _prefDownloadedPlacesVersion =
      'paraat_downloaded_places_version_v1';
  static const _prefDownloadedPlacesDate = 'paraat_downloaded_places_date_v1';
  static const _prefRadioStreamsVersion = 'paraat_radio_streams_version_v1';
  static const _prefRadioStreamsDate = 'paraat_radio_streams_date_v1';
  static const _prefRadioStreamOverrides = 'paraat_radio_stream_overrides_v1';
  static const _prefRadioFavorites = 'paraat_radio_favorites_v1';

  static const String defaultMapManifestUrl =
      ParaatConstants.defaultMapManifestUrl;

  final LiveGovService _liveService;
  late final EmergencyRadioController _radio;
  final bool autoFetchLive;
  SharedPreferences? _prefs;

  ThemeMode _themeMode = ThemeMode.dark;
  ParaatStorageSource _storage;
  ParaatManifest? _manifest;
  List<ParaatPlace> _places = const [];
  List<ParaatPlace> _emergencyPois = const [];
  final Map<String, String> _guideTextCache = {};
  Set<String> _completedChecklist = <String>{};

  PersonalEmergencyPlan _noodplan = const PersonalEmergencyPlan();
  LiveGovSnapshot _liveSnapshot = const LiveGovSnapshot();
  String _mapManifestUrl = defaultMapManifestUrl;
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
  bool? _isOnline;
  bool _isRefreshingLive = false;
  String? _liveStatusNote;
  double? _gpsLatitude;
  double? _gpsLongitude;
  DetectedRadioRegion? _detectedGpsRegion;
  bool _isRefreshingGps = false;
  String? _gpsError;

  bool _isLoading = true;
  String? _errorMessage;
  int _selectedNavIndex = ParaatTab.start.index;
  ParaatPlace? _focusedMapPlace;
  NlAlertItem? _focusedNlAlert;

  ThemeMode get themeMode => _themeMode;
  ParaatStorageSource get storage => _storage;
  ParaatManifest? get manifest => _manifest;
  List<ParaatPlace> get places => _places;
  List<ParaatPlace> get emergencyPois => _emergencyPois;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  int get selectedNavIndex => _selectedNavIndex;
  ParaatPlace? get focusedMapPlace => _focusedMapPlace;
  NlAlertItem? get focusedNlAlert => _focusedNlAlert;

  PersonalEmergencyPlan get noodplan => _noodplan;
  NlProvinceInfo get selectedProvinceInfo =>
      ParaatNetherlandsData.provinceByName(
        _detectedGpsRegion?.provinceName ?? _noodplan.province,
      );
  LiveGovSnapshot get liveSnapshot => _liveSnapshot;
  List<NlAlertItem> get activeNlAlerts =>
      _liveSnapshot.activeNlAlertsAt(DateTime.now());
  List<NlAlertItem> get activeNlAlertsNearUser {
    final lat = _gpsLatitude;
    final lng = _gpsLongitude;
    if (lat == null || lng == null) return const [];
    return activeNlAlerts
        .where((a) => a.isNearPoint(lat, lng))
        .toList(growable: false);
  }

  List<NlAlertItem> get recentNlAlerts => _liveSnapshot.nlAlerts;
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
  bool? get isOnline => _isOnline;
  bool get isRefreshingLive => _isRefreshingLive;
  String? get liveStatusNote => _liveStatusNote;
  EmergencyRadioController get radio => _radio;
  double? get gpsLatitude => _gpsLatitude;
  double? get gpsLongitude => _gpsLongitude;
  bool get hasGpsLocation => _gpsLatitude != null && _gpsLongitude != null;
  DetectedRadioRegion? get detectedGpsRegion => _detectedGpsRegion;
  bool get isRefreshingGps => _isRefreshingGps;
  String? get gpsError => _gpsError;

  /// Regionale rampenzender(s) voor de actuele GPS-locatie indien bekend,
  /// anders op basis van de gekozen provincie in het Noodplan.
  List<EmergencyRadioStation> get effectiveRegionalRadioStations {
    final gpsRegion = _detectedGpsRegion;
    if (gpsRegion != null) return [gpsRegion.station];
    return ParaatRadioStations.forProvince(_noodplan.province);
  }

  /// Leesbare regiotekst voor de Noodradio (toont GPS-stad/provincie zodra bekend).
  String get effectiveRadioRegionLabel {
    final gpsRegion = _detectedGpsRegion;
    if (gpsRegion != null) {
      return '${gpsRegion.provinceName} (GPS • ${gpsRegion.nearestCity})';
    }
    return selectedProvinceInfo.name;
  }

  /// Werk de laatst bekende GPS-locatie bij zodat de Noodradio automatisch de
  /// juiste regionale rampenzender toont.
  void updateGpsLocation(double lat, double lng) {
    final prevRegion = _detectedGpsRegion;
    final nextRegion = ParaatRadioStations.detectByLocation(lat, lng);
    final regionChanged =
        prevRegion == null ||
        prevRegion.station.id != nextRegion.station.id ||
        prevRegion.nearestCity != nextRegion.nearestCity;
    _gpsLatitude = lat;
    _gpsLongitude = lng;
    _detectedGpsRegion = nextRegion;
    _gpsError = null;
    if (regionChanged) {
      notifyListeners();
    }
  }

  /// Haalt de actuele GPS-positie op (zonder pop-up wanneer [requestPermission]
  /// false is) en werkt direct provincie, rampenzender en NL-Alert regio bij.
  /// Retourneert een duidelijke Nederlandse foutmelding bij problemen, of `null` bij succes.
  Future<String?> refreshGpsLocation({bool requestPermission = true}) async {
    if (_isRefreshingGps) return null;
    if (requestPermission) {
      _isRefreshingGps = true;
      _gpsError = null;
      notifyListeners();
    }

    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        const msg =
            'GPS staat uit op dit toestel. Schakel locatievoorziening in voor nauwkeurige noodmeldingen en kaarten.';
        if (requestPermission) _gpsError = msg;
        return msg;
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied && requestPermission) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied) {
        const msg = 'Locatietoestemming niet verleend.';
        if (requestPermission) _gpsError = msg;
        return msg;
      }
      if (permission == LocationPermission.deniedForever) {
        const msg =
            'Locatietoestemming permanent geblokkeerd. Sta locatie toe in toestelinstellingen.';
        if (requestPermission) _gpsError = msg;
        return msg;
      }

      if (!_isRefreshingGps) {
        _isRefreshingGps = true;
        notifyListeners();
      }

      final lastKnown = await Geolocator.getLastKnownPosition();
      if (lastKnown != null) {
        updateGpsLocation(lastKnown.latitude, lastKnown.longitude);
      }

      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.low,
          timeLimit: Duration(seconds: 10),
        ),
      );
      updateGpsLocation(pos.latitude, pos.longitude);
      _gpsError = null;
      return null;
    } catch (_) {
      const msg =
          'GPS-locatie kon niet worden bepaald. Ga bij het raam of naar buiten en probeer opnieuw.';
      if (requestPermission) _gpsError = msg;
      return msg;
    } finally {
      _isRefreshingGps = false;
      notifyListeners();
    }
  }

  /// Voert 1 lichte achtergrondcheck uit om direct op de starttegel en in de
  /// AppBar aan te geven of een kwartaalupdate of offline kaart klaarstaat.
  Future<void> checkUpdatesInBackground({
    MapDownloadService? mapService,
  }) async {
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

      setPendingUpdateStatus(
        count: missingReasons.length,
        summary: missingReasons.isEmpty ? null : missingReasons.join(', '),
      );
    } catch (_) {
      // Negeer stil in test- of niet-ondersteunde omgevingen.
    } finally {
      if (owns) service.dispose();
    }
  }

  /// KNMI-waarschuwingen die relevant zijn voor de door de gebruiker gekozen provincie.
  List<KnmiWeatherAlert> get alertsForSelectedProvince {
    final prov = selectedProvinceInfo;
    return _liveSnapshot.knmiAlerts
        .where((a) => prov.matchesArea(a.area))
        .toList();
  }

  bool isChecklistDone(String key) => _completedChecklist.contains(key);

  Future<SharedPreferences> _getPrefs() async =>
      _prefs ??= await SharedPreferences.getInstance();

  Future<void> initialize() async {
    _isLoading = true;
    notifyListeners();

    final prefs = await _getPrefs();
    final savedTheme = prefs.getString(_prefThemeMode);
    _themeMode = savedTheme == 'light' ? ThemeMode.light : ThemeMode.dark;

    _completedChecklist =
        (prefs.getStringList(_prefChecklist) ?? const <String>[]).toSet();

    _noodplan =
        _decodePrefJson(
          prefs.getString(_prefNoodplan),
          PersonalEmergencyPlan.fromJson,
        ) ??
        const PersonalEmergencyPlan();

    _liveSnapshot =
        _decodePrefJson(
          prefs.getString(_prefLiveCache),
          LiveGovSnapshot.fromJson,
        ) ??
        const LiveGovSnapshot();

    _mapManifestUrl =
        prefs.getString(_prefMapManifestUrl) ?? defaultMapManifestUrl;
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
          _radioStreamOverrides = {
            for (final entry in decoded.entries)
              entry.key.toString(): entry.value.toString(),
          };
        }
      } catch (_) {}
    }
    _radio.setStreamUrlOverrides(_radioStreamOverrides);

    _radio.loadSavedFavorites(
      prefs.getStringList(_prefRadioFavorites) ?? const <String>[],
    );
    _radio.ensureDefaultStation(ParaatRadioStations.npoRadio1);

    final savedPath = prefs.getString(_prefStickPath);
    if (savedPath != null && savedPath.isNotEmpty) {
      final restored = await openPersistedStick(savedPath);
      if (restored != null) {
        _storage = restored;
      }
    }

    await _loadCurrentStorage(notifyStart: false);

    // Haal live NL-Alert/KNMI/NOS-data, stille GPS en update-status niet-blokkerend op.
    if (autoFetchLive) {
      unawaited(refreshLiveData());
      unawaited(refreshGpsLocation(requestPermission: false));
      unawaited(checkUpdatesInBackground());
    }
  }

  T? _decodePrefJson<T>(
    String? raw,
    T Function(Map<String, dynamic>) fromJson,
  ) {
    if (raw == null || raw.isEmpty) return null;
    try {
      return fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  Future<void> refreshLiveData() async {
    if (_isRefreshingLive) return;
    _isRefreshingLive = true;
    notifyListeners();

    try {
      final outcome = await _liveService.fetchLatest(fallback: _liveSnapshot);
      _isOnline = outcome.isOnline;
      _liveSnapshot = outcome.snapshot;
      _liveStatusNote = outcome.note;

      if (outcome.isOnline) {
        final prefs = await _getPrefs();
        await prefs.setString(
          _prefLiveCache,
          jsonEncode(_liveSnapshot.toJson()),
        );
      }
    } catch (_) {
      _isOnline = false;
      _liveStatusNote =
          'Offline modus — opgeslagen Nederlandse noodbibliotheek actief.';
    } finally {
      _isRefreshingLive = false;
      notifyListeners();
    }
  }

  Future<void> saveNoodplan(PersonalEmergencyPlan updated) async {
    _noodplan = updated;
    notifyListeners();
    final prefs = await _getPrefs();
    await prefs.setString(_prefNoodplan, jsonEncode(_noodplan.toJson()));
  }

  Future<void> markKitCheckedToday() {
    return saveNoodplan(
      _noodplan.copyWith(lastKitCheckIso: DateTime.now().toIso8601String()),
    );
  }

  Future<void> setMapManifestUrl(String url) async {
    _mapManifestUrl = url.trim();
    notifyListeners();
    final prefs = await _getPrefs();
    await prefs.setString(_prefMapManifestUrl, _mapManifestUrl);
  }

  static DateTime? _parseReleaseDate(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    final normalized = raw.trim().replaceAll('.', '-');
    return DateTime.tryParse(normalized);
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
    final prefs = await _getPrefs();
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
    final prefs = await _getPrefs();
    await prefs.setString(_prefDownloadedPlacesVersion, version);
    await prefs.setString(_prefDownloadedPlacesDate, _downloadedPlacesDateIso!);
  }

  Future<void> applyRadioStreamUpdate({
    required Map<String, String> overrides,
    String? version,
    String? releasedAt,
  }) async {
    _radioStreamOverrides = Map<String, String>.unmodifiable(overrides);
    _radio.setStreamUrlOverrides(_radioStreamOverrides);
    if (version != null && version.trim().isNotEmpty) {
      _radioStreamsVersion = version.trim();
    }
    _radioStreamsDateIso = (releasedAt != null && releasedAt.trim().isNotEmpty)
        ? releasedAt.trim()
        : DateTime.now().toIso8601String();
    notifyListeners();

    final prefs = await _getPrefs();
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
    setPendingUpdateStatus(
      count: value ? (_pendingUpdatesCount > 0 ? _pendingUpdatesCount : 1) : 0,
      summary: value ? _pendingUpdatesSummary : null,
    );
  }

  void setPendingUpdateStatus({required int count, String? summary}) {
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

  Future<void> _loadCurrentStorage({bool notifyStart = true}) async {
    _isLoading = true;
    _errorMessage = null;
    if (notifyStart) {
      notifyListeners();
    }

    try {
      final rawManifest = await _storage.readText('paraat.json');
      final decoded = jsonDecode(rawManifest) as Map<String, dynamic>;
      _manifest = ParaatManifest.fromJson(decoded);

      await _loadPlacesFromBestSource();

      _guideTextCache.clear();
      for (final guide in _manifest!.guides) {
        try {
          _guideTextCache[guide.id] = await _storage.readText(
            guide.relativePath,
          );
        } catch (_) {}
      }
    } catch (e) {
      _errorMessage = 'Kon PARAAT-inhoud niet laden: $e';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> reloadPlacesFromLocal({MapDownloadService? mapService}) async {
    await _loadPlacesFromBestSource(mapService: mapService);
    notifyListeners();
  }

  void _setPlaces(List<ParaatPlace> loaded) {
    _places = loaded;
    _emergencyPois = loaded.where((p) => p.isEmergencyPoi).toList()
      ..sort((a, b) => a.mapPriority.compareTo(b.mapPriority));
  }

  List<ParaatPlace> _decodePlacesList(String rawJson) {
    final decoded = jsonDecode(rawJson) as List<dynamic>;
    return decoded
        .map((e) => ParaatPlace.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> _loadPlacesFromBestSource({
    MapDownloadService? mapService,
  }) async {
    final ownsService = mapService == null;
    final activeService = mapService ?? MapDownloadService();
    try {
      // 1. Gebruik eerst een lokaal bijgewerkte plaatsen_nederland.json (van GitHub Releases)
      final downloadedText = await activeService.readDownloadedPlacesText();
      if (downloadedText != null) {
        _setPlaces(_decodePlacesList(downloadedText));
        return;
      }
    } catch (_) {
      // Val veilig terug op ingebouwde noodlocaties.
    } finally {
      if (ownsService) activeService.dispose();
    }

    // 2. Fallback: ingebouwde noodlocaties uit de app
    final placesPath =
        _manifest?.mapConfig.placesIndexPath ??
        '04_Kaarten/plaatsen_nederland.json';
    if (await _storage.exists(placesPath)) {
      final rawPlaces = await _storage.readText(placesPath);
      _setPlaces(_decodePlacesList(rawPlaces));
    } else {
      _setPlaces(const []);
    }
  }

  Future<String> loadGuideMarkdown(ParaatGuide guide) async {
    final cached = _guideTextCache[guide.id];
    if (cached != null) return cached;
    final text = await _storage.readText(guide.relativePath);
    _guideTextCache[guide.id] = text;
    return text;
  }

  Future<void> toggleThemeMode() async {
    _themeMode = _themeMode == ThemeMode.dark
        ? ThemeMode.light
        : ThemeMode.dark;
    notifyListeners();

    final prefs = await _getPrefs();
    await prefs.setString(
      _prefThemeMode,
      _themeMode == ThemeMode.light ? 'light' : 'dark',
    );
  }

  Future<void> toggleChecklistItem(String key) async {
    if (_completedChecklist.contains(key)) {
      _completedChecklist.remove(key);
    } else {
      _completedChecklist.add(key);
    }
    notifyListeners();

    final prefs = await _getPrefs();
    await prefs.setStringList(_prefChecklist, _completedChecklist.toList());
  }

  Future<String?> connectExternalStick() async {
    final result = await pickParaatStick();
    if (result.cancelled) return null;
    if (result.source == null) {
      return result.message ?? 'Kon externe map of USB-stick niet koppelen.';
    }

    await _storage.close();
    _storage = result.source!;
    final prefs = await _getPrefs();
    if (_storage.persistedPath != null) {
      await prefs.setString(_prefStickPath, _storage.persistedPath!);
    } else {
      await prefs.remove(_prefStickPath);
    }

    await _loadCurrentStorage();
    return null;
  }

  Future<void> useBuiltInLibrary() async {
    await _storage.close();
    _storage = DemoStorageSource();
    final prefs = await _getPrefs();
    await prefs.remove(_prefStickPath);
    await _loadCurrentStorage();
  }

  void selectNavIndex(int index) {
    if (_selectedNavIndex == index) return;
    _selectedNavIndex = index;
    notifyListeners();
  }

  void openPlaceOnMap(ParaatPlace place) {
    _focusedMapPlace = place;
    _focusedNlAlert = null;
    _selectedNavIndex = ParaatTab.kaarten.index;
    notifyListeners();
  }

  void clearFocusedMapPlace() {
    _focusedMapPlace = null;
  }

  void openNlAlertOnMap(NlAlertItem alert) {
    _focusedNlAlert = alert;
    _focusedMapPlace = null;
    _selectedNavIndex = ParaatTab.kaarten.index;
    notifyListeners();
  }

  void clearFocusedNlAlert() {
    _focusedNlAlert = null;
  }

  List<ParaatSearchHit> search(String rawQuery) {
    final query = rawQuery.trim().toLowerCase();
    final m = _manifest;
    if (query.isEmpty || m == null) return const [];

    final hits = <ParaatSearchHit>[];

    for (final guide in m.guides) {
      if (guide.matchesQuery(
        query,
        cachedBody: _guideTextCache[guide.id] ?? '',
      )) {
        hits.add(
          ParaatSearchHit(
            kind: SearchHitKind.guide,
            title: guide.title,
            subtitle: guide.summary,
            category: guide.category,
            guide: guide,
          ),
        );
      }
    }

    for (final doc in m.documents) {
      if (doc.matchesQuery(query)) {
        hits.add(
          ParaatSearchHit(
            kind: SearchHitKind.document,
            title: doc.title,
            subtitle: '${doc.summary} • PDF (${doc.pages} pag.)',
            category: doc.category,
            document: doc,
          ),
        );
      }
    }

    for (final video in m.videos) {
      if (video.matchesQuery(query)) {
        hits.add(
          ParaatSearchHit(
            kind: SearchHitKind.video,
            title: video.title,
            subtitle: '${video.summary} • Video (${video.durationLabel})',
            category: video.category,
            video: video,
          ),
        );
      }
    }

    var placeHits = 0;
    for (final place in _places) {
      if (place.matchesQuery(query)) {
        hits.add(
          ParaatSearchHit(
            kind: SearchHitKind.place,
            title: place.name,
            subtitle: '${place.subtitle} • Toon op kaart van Nederland',
            category: ParaatCategory.kaarten,
            place: place,
          ),
        );
        placeHits++;
        if (placeHits >= 25) break;
      }
    }

    return hits;
  }

  Future<void> _persistRadioFavorites(List<String> favoriteIds) async {
    final prefs = await _getPrefs();
    await prefs.setStringList(_prefRadioFavorites, favoriteIds);
  }

  @override
  void dispose() {
    _radio.dispose();
    _liveService.dispose();
    unawaited(_storage.close());
    super.dispose();
  }
}

class ParaatScope extends InheritedNotifier<ParaatAppState> {
  const ParaatScope({
    super.key,
    required ParaatAppState state,
    required super.child,
  }) : super(notifier: state);

  static ParaatAppState? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ParaatScope>()?.notifier;

  static ParaatAppState of(BuildContext context) {
    final notifier = maybeOf(context);
    assert(notifier != null, 'ParaatScope niet gevonden in widget tree');
    return notifier!;
  }
}
