import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
      'https://github.com/plotsklapps/PARAAT/releases/latest/download/maps_manifest.json';

  final LiveGovService _liveService;
  final bool autoFetchLive;

  ThemeMode _themeMode = ThemeMode.dark;
  ParaatStorageSource _storage = DemoStorageSource();
  ParaatManifest? _manifest;
  List<ParaatPlace> _places = const [];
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
  int _selectedNavIndex = 0;
  ParaatPlace? _focusedMapPlace;

  ThemeMode get themeMode => _themeMode;
  ParaatStorageSource get storage => _storage;
  ParaatManifest? get manifest => _manifest;
  List<ParaatPlace> get places => _places;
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

  Future<void> initialize() async {
    _isLoading = true;
    notifyListeners();

    final prefs = await SharedPreferences.getInstance();
    final savedTheme = prefs.getString(_prefThemeMode);
    _themeMode = savedTheme == 'light' ? ThemeMode.light : ThemeMode.dark;

    _completedChecklist =
        (prefs.getStringList(_prefChecklist) ?? const <String>[]).toSet();

    final rawPlan = prefs.getString(_prefNoodplan);
    if (rawPlan != null && rawPlan.isNotEmpty) {
      try {
        _noodplan = PersonalEmergencyPlan.fromJson(
          jsonDecode(rawPlan) as Map<String, dynamic>,
        );
      } catch (_) {}
    }

    final rawLive = prefs.getString(_prefLiveCache);
    if (rawLive != null && rawLive.isNotEmpty) {
      try {
        _liveSnapshot = LiveGovSnapshot.fromJson(
          jsonDecode(rawLive) as Map<String, dynamic>,
        );
      } catch (_) {}
    }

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

    await _loadCurrentStorage();

    // Haal live KNMI- & Rijksoverheid-data niet-blokkerend op zodat de app altijd direct start.
    if (autoFetchLive) {
      refreshLiveData();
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
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(
          _prefLiveCache,
          jsonEncode(_liveSnapshot.toJson()),
        );
      }
    } catch (_) {
      _isOnline = false;
      _liveStatusNote = 'Offline modus — opgeslagen Nederlandse noodbibliotheek actief.';
    } finally {
      _isRefreshingLive = false;
      notifyListeners();
    }
  }

  Future<void> saveNoodplan(PersonalEmergencyPlan updated) async {
    _noodplan = updated;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefNoodplan, jsonEncode(_noodplan.toJson()));
  }

  Future<void> markKitCheckedToday() {
    return saveNoodplan(
      _noodplan.copyWith(lastKitCheckIso: DateTime.now().toIso8601String()),
    );
  }

  Future<void> saveOfflineRoute(SavedOfflineRoute route) async {
    _savedRoutes = [
      route,
      ..._savedRoutes.where((r) => r.id != route.id),
    ];
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _prefSavedRoutes,
      jsonEncode(_savedRoutes.map((e) => e.toJson()).toList()),
    );
  }

  Future<void> deleteOfflineRoute(String id) async {
    _savedRoutes = _savedRoutes.where((r) => r.id != id).toList();
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _prefSavedRoutes,
      jsonEncode(_savedRoutes.map((e) => e.toJson()).toList()),
    );
  }

  Future<void> setMapManifestUrl(String url) async {
    _mapManifestUrl = url.trim();
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefMapManifestUrl, _mapManifestUrl);
  }

  Future<void> setDownloadedMapVersion(String? version) async {
    _downloadedMapVersion = version;
    _mapReloadRevision++;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    if (version == null) {
      await prefs.remove(_prefDownloadedMapVersion);
    } else {
      await prefs.setString(_prefDownloadedMapVersion, version);
    }
  }

  Future<void> _loadCurrentStorage() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final rawManifest = await _storage.readText('paraat.json');
      final decoded = jsonDecode(rawManifest) as Map<String, dynamic>;
      _manifest = ParaatManifest.fromJson(decoded);

      await _loadPlacesFromBestSource();

      _guideTextCache.clear();
      for (final guide in _manifest!.guides) {
        try {
          _guideTextCache[guide.id] = await _storage.readText(guide.relativePath);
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

  Future<void> _loadPlacesFromBestSource() async {
    final mapService = MapDownloadService();
    try {
      // 1. Gebruik eerst een lokaal bijgewerkte plaatsen_nederland.json (van GitHub Releases)
      final downloadedText = await mapService.readDownloadedPlacesText();
      if (downloadedText != null) {
        final decoded = jsonDecode(downloadedText) as List<dynamic>;
        _places = decoded
            .map((e) => ParaatPlace.fromJson(e as Map<String, dynamic>))
            .toList();
        return;
      }
    } catch (_) {
      // Val veilig terug op ingebouwde noodlocaties.
    } finally {
      mapService.dispose();
    }

    // 2. Fallback: ingebouwde noodlocaties uit de app
    final placesPath = _manifest?.mapConfig.placesIndexPath ??
        '04_Kaarten/plaatsen_nederland.json';
    if (await _storage.exists(placesPath)) {
      final rawPlaces = await _storage.readText(placesPath);
      final decodedPlaces = jsonDecode(rawPlaces) as List<dynamic>;
      _places = decodedPlaces
          .map((e) => ParaatPlace.fromJson(e as Map<String, dynamic>))
          .toList();
    } else {
      _places = const [];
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
    _themeMode =
        _themeMode == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
    notifyListeners();

    final prefs = await SharedPreferences.getInstance();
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

    final prefs = await SharedPreferences.getInstance();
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
    final prefs = await SharedPreferences.getInstance();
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
    final prefs = await SharedPreferences.getInstance();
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
    _selectedNavIndex = 4; // Kaarten tab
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
      final body = (_guideTextCache[guide.id] ?? '').toLowerCase();
      final matches = guide.title.toLowerCase().contains(query) ||
          guide.summary.toLowerCase().contains(query) ||
          guide.tags.any((t) => t.toLowerCase().contains(query)) ||
          body.contains(query);
      if (matches) {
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
      final matches = doc.title.toLowerCase().contains(query) ||
          doc.summary.toLowerCase().contains(query) ||
          doc.tags.any((t) => t.toLowerCase().contains(query));
      if (matches) {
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
      final matches = video.title.toLowerCase().contains(query) ||
          video.summary.toLowerCase().contains(query) ||
          video.tags.any((t) => t.toLowerCase().contains(query));
      if (matches) {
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
      final matches = place.name.toLowerCase().contains(query) ||
          place.region.toLowerCase().contains(query) ||
          place.kindLabel.toLowerCase().contains(query) ||
          (place.address?.toLowerCase().contains(query) ?? false);
      if (matches) {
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
