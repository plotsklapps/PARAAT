import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/nl_provinces.dart';
import '../data/nl_radio_stations.dart';
import '../models/ikredme_guide.dart';
import '../models/knmi_alert.dart';
import '../models/nl_alert.dart';
import '../models/radio_station.dart';
import '../services/gov/live_gov_service.dart';
import '../services/storage/ikredme_storage.dart';
import 'emergency_radio_controller.dart';
import 'handbook_controller.dart';
import 'library_controller.dart';
import 'live_gov_controller.dart';
import 'location_controller.dart';
import 'navigation_controller.dart';
import 'noodplan_controller.dart';
import 'theme_controller.dart';
import 'updates_controller.dart';

/// Centrale, lichte coordinator van IkRedMe die alle losse Flutter-native
/// controllers bezit, eenmalig initialiseert en enkele domeinoverstijgende
/// afgeleide waarden aanbiedt.
class IkRedMeAppState extends ChangeNotifier {
  IkRedMeAppState({
    LiveGovService? liveService,
    RadioAudioBackend? radioBackend,
    IkRedMeStorageSource? initialStorage,
    HandbookController? handbookController,
    this.autoFetchLive = true,
  }) : theme = ThemeController(),
       navigation = NavigationController(),
       location = LocationController(),
       noodplan = NoodplanController(),
       live = LiveGovController(service: liveService),
       library = LibraryController(initialStorage: initialStorage),
       handbook = handbookController ?? HandbookController() {
    radio = EmergencyRadioController(
      backend: radioBackend,
      onSaveFavorites: _persistRadioFavorites,
    );
    updates = UpdatesController(
      onRadioOverridesChanged: radio.setStreamUrlOverrides,
    );

    for (final controller in _observedControllers) {
      controller.addListener(notifyListeners);
    }
  }

  static const _prefRadioFavorites = 'ikredme_radio_favorites_v1';

  final bool autoFetchLive;
  SharedPreferences? _prefs;

  final ThemeController theme;
  final NavigationController navigation;
  final LocationController location;
  final NoodplanController noodplan;
  final LiveGovController live;
  final LibraryController library;
  final HandbookController handbook;
  late final UpdatesController updates;
  late final EmergencyRadioController radio;

  /// Controllers die wijzigingen doorgeven aan [IkRedMeScope].
  /// [radio] blijft bewust apart zodat frequentie-draaien met 60fps niet de
  /// hele widget-tree herbouwt; radio-widgets luisteren zelf via [ListenableBuilder].
  List<ChangeNotifier> get _observedControllers => [
    theme,
    navigation,
    location,
    noodplan,
    live,
    library,
    handbook,
    updates,
  ];

  // --- Domeinoverstijgende afgeleide getters ---

  NlProvinceInfo get selectedProvinceInfo =>
      IkRedMeNetherlandsData.provinceByName(
        location.detectedRegion?.provinceName ?? noodplan.plan.province,
      );

  List<NlAlertItem> get activeNlAlertsNearUser =>
      live.activeNlAlertsNear(location.latitude, location.longitude);

  List<KnmiWeatherAlert> get alertsForSelectedProvince =>
      live.alertsForProvince(selectedProvinceInfo);

  /// Regionale rampenzender(s) voor de actuele GPS-locatie indien bekend,
  /// anders op basis van de gekozen provincie in het Noodplan.
  List<EmergencyRadioStation> get effectiveRegionalRadioStations {
    final gpsRegion = location.detectedRegion;
    if (gpsRegion != null) return [gpsRegion.station];
    return IkRedMeRadioStations.forProvince(noodplan.plan.province);
  }

  /// Leesbare regiotekst voor de Noodradio (toont GPS-stad/provincie zodra bekend).
  String get effectiveRadioRegionLabel {
    final gpsRegion = location.detectedRegion;
    if (gpsRegion != null) {
      return '${gpsRegion.provinceName} (GPS • ${gpsRegion.nearestCity})';
    }
    return selectedProvinceInfo.name;
  }

  /// Globale offline zoekfunctie over de IkRedMe-handboeken (EHBO & Overleven)
  /// én de overige offline bibliotheek.
  List<IkRedMeSearchHit> searchAll(String rawQuery) {
    final query = rawQuery.trim();
    if (query.isEmpty) return const [];

    final handbookHits = handbook
        .searchAll(query)
        .map(
          (topic) => IkRedMeSearchHit(
            kind: SearchHitKind.handbookTopic,
            title: topic.title,
            subtitle:
                '${topic.kind.shortLabel} • ${topic.urgency.label} • ${topic.categoryName}',
            category: topic.kind.searchCategory,
            handbookTopic: topic,
          ),
        );

    return [...handbookHits, ...library.search(query)];
  }

  Future<void> initialize() async {
    final prefs = _prefs ??= await SharedPreferences.getInstance();

    theme.loadFromPrefs(prefs);
    noodplan.loadFromPrefs(prefs);
    live.loadFromPrefs(prefs);
    updates.loadFromPrefs(prefs);

    radio.loadSavedFavorites(
      prefs.getStringList(_prefRadioFavorites) ?? const <String>[],
    );
    radio.ensureDefaultStation(IkRedMeRadioStations.npoRadio1);

    await Future.wait([library.initialize(prefs), handbook.initialize()]);

    if (autoFetchLive) {
      unawaited(live.refresh());
      unawaited(location.refresh(requestPermission: false));
      unawaited(updates.checkInBackground());
    }
  }

  Future<void> _persistRadioFavorites(List<String> favoriteIds) async {
    final prefs = _prefs ??= await SharedPreferences.getInstance();
    await prefs.setStringList(_prefRadioFavorites, favoriteIds);
  }

  @override
  void dispose() {
    for (final controller in _observedControllers) {
      controller.removeListener(notifyListeners);
      controller.dispose();
    }
    radio.dispose();
    super.dispose();
  }
}
