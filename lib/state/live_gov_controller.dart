import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/nl_provinces.dart';
import '../models/knmi_alert.dart';
import '../models/live_gov_snapshot.dart';
import '../models/nl_alert.dart';
import '../services/gov/live_gov_service.dart';
import '../services/media/news_image_cache.dart';

/// Beheert live overheidsdata (NL-Alert, KNMI-waarschuwingen en NOS Nieuws),
/// online-status en offline caching inclusief nieuwsafbeeldingen.
class LiveGovController extends ChangeNotifier {
  LiveGovController({LiveGovService? service})
    : _service = service ?? LiveGovService();

  static const _prefLiveCache = 'ikredme_live_cache_v1';

  final LiveGovService _service;
  SharedPreferences? _prefs;

  LiveGovSnapshot _snapshot = const LiveGovSnapshot();
  bool? _isOnline;
  bool _isRefreshing = false;
  String? _statusNote;

  LiveGovSnapshot get snapshot => _snapshot;
  bool? get isOnline => _isOnline;
  bool get isRefreshing => _isRefreshing;
  String? get statusNote => _statusNote;

  List<NlAlertItem> get activeNlAlerts =>
      _snapshot.activeNlAlertsAt(DateTime.now());

  List<NlAlertItem> get recentNlAlerts => _snapshot.nlAlerts;

  List<KnmiWeatherAlert> get recentKnmiAlerts => _snapshot.knmiAlertHistory;

  List<NlAlertItem> activeNlAlertsNear(double? lat, double? lng) {
    if (lat == null || lng == null) return const [];
    return activeNlAlerts
        .where((a) => a.isNearPoint(lat, lng))
        .toList(growable: false);
  }

  List<KnmiWeatherAlert> alertsForProvince(NlProvinceInfo province) {
    return _snapshot.knmiAlerts
        .where((a) => province.matchesArea(a.area))
        .toList();
  }

  void loadFromPrefs(SharedPreferences prefs) {
    _prefs = prefs;
    final raw = prefs.getString(_prefLiveCache);
    if (raw != null && raw.isNotEmpty) {
      try {
        _snapshot = LiveGovSnapshot.fromJson(
          jsonDecode(raw) as Map<String, dynamic>,
        );
      } catch (_) {
        _snapshot = const LiveGovSnapshot();
      }
    } else {
      _snapshot = const LiveGovSnapshot();
    }
    notifyListeners();
  }

  Future<void> refresh() async {
    if (_isRefreshing) return;
    _isRefreshing = true;
    notifyListeners();

    try {
      final outcome = await _service.fetchLatest(fallback: _snapshot);
      _isOnline = outcome.isOnline;
      _snapshot = outcome.snapshot;
      _statusNote = outcome.note;

      if (outcome.isOnline) {
        if (_snapshot.govNews.isNotEmpty) {
          final cachedNews = await cacheNewsImages(_snapshot.govNews);
          _snapshot = _snapshot.copyWith(govNews: cachedNews);
        }
        final prefs = _prefs ??= await SharedPreferences.getInstance();
        await prefs.setString(_prefLiveCache, jsonEncode(_snapshot.toJson()));
      }
    } catch (_) {
      _isOnline = false;
      _statusNote =
          'Offline modus — opgeslagen Nederlandse noodbibliotheek actief.';
    } finally {
      _isRefreshing = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _service.dispose();
    super.dispose();
  }
}
