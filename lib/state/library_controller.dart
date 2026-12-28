import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../constants/app_constants.dart';
import '../models/paraat_category.dart';
import '../models/paraat_guide.dart';
import '../models/paraat_place.dart';
import '../services/maps/map_download_service.dart';
import '../services/storage/demo_storage_source.dart';
import '../services/storage/paraat_storage.dart';
import '../services/storage/platform_storage.dart';

/// Beheert de offline PARAAT.-bibliotheek (ingebouwd of vanaf een gekoppelde
/// USB-stick), noodgidsen, plaatsen-index en offline zoekfunctie.
class LibraryController extends ChangeNotifier {
  LibraryController({ParaatStorageSource? initialStorage})
    : _storage = initialStorage ?? DemoStorageSource();

  static const _prefStickPath = 'paraat_stick_path';

  SharedPreferences? _prefs;
  ParaatStorageSource _storage;
  ParaatManifest? _manifest;
  List<ParaatPlace> _places = const [];
  List<ParaatPlace> _emergencyPois = const [];
  final Map<String, String> _guideTextCache = {};
  bool _isLoading = true;
  String? _errorMessage;

  ParaatStorageSource get storage => _storage;
  ParaatManifest? get manifest => _manifest;
  List<ParaatPlace> get places => _places;
  List<ParaatPlace> get emergencyPois => _emergencyPois;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  Future<void> initialize(SharedPreferences prefs) async {
    _prefs = prefs;
    final savedPath = prefs.getString(_prefStickPath);
    if (savedPath != null && savedPath.isNotEmpty) {
      final restored = await openPersistedStick(savedPath);
      if (restored != null) {
        _storage = restored;
      }
    }
    await _loadCurrentStorage(notifyStart: false);
  }

  Future<void> reloadPlacesFromLocal({MapDownloadService? mapService}) async {
    await _loadPlacesFromBestSource(mapService: mapService);
    notifyListeners();
  }

  Future<String> loadGuideMarkdown(ParaatGuide guide) async {
    final cached = _guideTextCache[guide.id];
    if (cached != null) return cached;
    final text = await _storage.readText(guide.relativePath);
    _guideTextCache[guide.id] = text;
    return text;
  }

  Future<String?> connectExternalStick() async {
    final result = await pickParaatStick();
    if (result.cancelled) return null;
    if (result.source == null) {
      return result.message ?? 'Kon externe map of USB-stick niet koppelen.';
    }

    await _storage.close();
    _storage = result.source!;
    final prefs = _prefs ??= await SharedPreferences.getInstance();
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
    final prefs = _prefs ??= await SharedPreferences.getInstance();
    await prefs.remove(_prefStickPath);
    await _loadCurrentStorage();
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
      _errorMessage = 'Kon ${ParaatConstants.appName}-inhoud niet laden: $e';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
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

  @override
  void dispose() {
    unawaited(_storage.close());
    super.dispose();
  }
}
