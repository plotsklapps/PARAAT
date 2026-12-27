import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/constants/app_constants.dart';
import '../core/data/nl_provinces.dart';
import '../core/maps/map_download_service.dart';
import '../core/models/noodplan_model.dart';
import '../core/models/paraat_models.dart';
import '../core/models/routing_models.dart';
import '../core/services/live_gov_service.dart';
import '../core/storage/demo_storage_source.dart';
import '../core/storage/paraat_storage.dart';
import '../core/storage/platform_storage.dart';

class ParaatAppState extends ChangeNotifier {
  ParaatAppState({LiveGovService? liveService, this.autoFetchLive = true})
    : _liveService = liveService ?? LiveGovService();

  static const _prefThemeMode = 'paraat_theme_mode';
  static const _prefStickPath = 'paraat_stick_path';
  static const _prefChecklist = 'paraat_checklist_done';
  static const _prefNoodplan = 'paraat_noodplan_v1';
  static const _prefLiveCache = 'paraat_live_cache_v1';
  static const _prefSavedRoutes = 'paraat_saved_routes_v1';
  static const _prefMapManifestUrl = 'paraat_map_manifest_url_v1';
  static const _prefDownloadedMapVersion = 'paraat_downloaded_map_version_v1';

  static const String defaultMapManifestUrl =
      ParaatConstants.defaultMapManifestUrl;

  final LiveGovService _liveService;
  final bool autoFetchLive;
  SharedPreferences? _prefs;

  ThemeMode _themeMode = ThemeMode.dark;
  ParaatStorageSource _storage = DemoStorageSource();
  ParaatManifest? _manifest;
  List<ParaatPlace> _places = const [];
  List<ParaatPlace> _emergencyPois = const [];
  final Map<String, String> _guideTextCache = {};
  Set<String> _completedChecklist = <String>{};

  PersonalEmergencyPlan _noodplan = const PersonalEmergencyPlan();
  LiveGovSnapshot _liveSnapshot = const LiveGovSnapshot();
  List<SavedOfflineRoute> _savedRoutes = const [];
  String _mapManifestUrl = defaultMapManifestUrl;
  String? _downloadedMapVersion;
  int _mapReloadRevision = 0;
  bool? _isOnline;
  bool _isRefreshingLive = false;
  String? _liveStatusNote;

  bool _isLoading = true;
  String? _errorMessage;
  int _selectedNavIndex = ParaatTab.start.index;
  ParaatPlace? _focusedMapPlace;

  ThemeMode get themeMode => _themeMode;
  ParaatStorageSource get storage => _storage;
  ParaatManifest? get manifest => _manifest;
  List<ParaatPlace> get places => _places;
  List<ParaatPlace> get emergencyPois => _emergencyPois;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  int get selectedNavIndex => _selectedNavIndex;
  ParaatPlace? get focusedMapPlace => _focusedMapPlace;

  PersonalEmergencyPlan get noodplan => _noodplan;
  NlProvinceInfo get selectedProvinceInfo =>
      ParaatNetherlandsData.provinceByName(_noodplan.province);
  LiveGovSnapshot get liveSnapshot => _liveSnapshot;
  List<SavedOfflineRoute> get savedRoutes => _savedRoutes;
  String get mapManifestUrl => _mapManifestUrl;
  String? get downloadedMapVersion => _downloadedMapVersion;
  int get mapReloadRevision => _mapReloadRevision;
  bool? get isOnline => _isOnline;
  bool get isRefreshingLive => _isRefreshingLive;
  String? get liveStatusNote => _liveStatusNote;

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

    final rawRoutes = prefs.getString(_prefSavedRoutes);
    if (rawRoutes != null && rawRoutes.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawRoutes) as List<dynamic>;
        _savedRoutes = decoded
            .map((e) => SavedOfflineRoute.fromJson(e as Map<String, dynamic>))
            .toList();
      } catch (_) {}
    }

    _mapManifestUrl =
        prefs.getString(_prefMapManifestUrl) ?? defaultMapManifestUrl;
    _downloadedMapVersion = prefs.getString(_prefDownloadedMapVersion);

    final savedPath = prefs.getString(_prefStickPath);
    if (savedPath != null && savedPath.isNotEmpty) {
      final restored = await openPersistedStick(savedPath);
      if (restored != null) {
        _storage = restored;
      }
    }

    await _loadCurrentStorage(notifyStart: false);

    // Haal live KNMI- & Rijksoverheid-data niet-blokkerend op zodat de app altijd direct start.
    if (autoFetchLive) {
      unawaited(refreshLiveData());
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

  Future<void> saveOfflineRoute(SavedOfflineRoute route) async {
    _savedRoutes = [route, ..._savedRoutes.where((r) => r.id != route.id)];
    notifyListeners();
    await _persistSavedRoutes();
  }

  Future<void> deleteOfflineRoute(String id) async {
    _savedRoutes = _savedRoutes.where((r) => r.id != id).toList();
    notifyListeners();
    await _persistSavedRoutes();
  }

  Future<void> _persistSavedRoutes() async {
    final prefs = await _getPrefs();
    await prefs.setString(
      _prefSavedRoutes,
      jsonEncode(_savedRoutes.map((e) => e.toJson()).toList()),
    );
  }

  Future<void> setMapManifestUrl(String url) async {
    _mapManifestUrl = url.trim();
    notifyListeners();
    final prefs = await _getPrefs();
    await prefs.setString(_prefMapManifestUrl, _mapManifestUrl);
  }

  Future<void> setDownloadedMapVersion(String? version) async {
    _downloadedMapVersion = version;
    _mapReloadRevision++;
    notifyListeners();
    final prefs = await _getPrefs();
    if (version == null) {
      await prefs.remove(_prefDownloadedMapVersion);
    } else {
      await prefs.setString(_prefDownloadedMapVersion, version);
    }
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

  Future<void> reloadPlacesFromLocal() async {
    await _loadPlacesFromBestSource();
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

  Future<void> _loadPlacesFromBestSource() async {
    final mapService = MapDownloadService();
    try {
      // 1. Gebruik eerst een lokaal bijgewerkte plaatsen_nederland.json (van GitHub Releases)
      final downloadedText = await mapService.readDownloadedPlacesText();
      if (downloadedText != null) {
        _setPlaces(_decodePlacesList(downloadedText));
        return;
      }
    } catch (_) {
      // Val veilig terug op ingebouwde noodlocaties.
    } finally {
      mapService.dispose();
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
    _selectedNavIndex = ParaatTab.kaarten.index;
    notifyListeners();
  }

  void clearFocusedMapPlace() {
    _focusedMapPlace = null;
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

  @override
  void dispose() {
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

  static ParaatAppState of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<ParaatScope>();
    assert(scope != null, 'ParaatScope niet gevonden in widget tree');
    return scope!.notifier!;
  }
}
