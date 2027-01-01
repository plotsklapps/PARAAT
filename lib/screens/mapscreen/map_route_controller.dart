import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';

import '../../models/ikredme_place.dart';
import '../../models/nl_alert.dart';
import '../../models/routing_models.dart';
import '../../services/location/pdok_location_service.dart';

/// Beheert zoekopdrachten (lokaal + PDOK), A→B-routeberekening, vrij meten,
/// POI-filters en geselecteerde kaartitems, losgekoppeld van de `FlutterMap`-UI.
class MapRouteController extends ChangeNotifier {
  MapRouteController({PdokLocationService? locationService})
    : _locationService = locationService ?? PdokLocationService();

  final PdokLocationService _locationService;
  final Distance _distanceCalc = const Distance();

  bool _disposed = false;

  // Zoeken
  String _placeQuery = '';
  List<IkRedMePlace> _onlineSearchHits = const [];
  bool _searchingOnline = false;
  Timer? _searchDebounce;

  // POI-filters & selecties
  final Set<EmergencyPoiKind> _enabledPoiKinds = EmergencyPoiKind.values
      .toSet();
  IkRedMePlace? _selectedPlace;
  NlAlertItem? _highlightedNlAlert;

  // A-naar-B routeberekening
  bool _distancePanelOpen = false;
  RouteTravelMode _travelMode = RouteTravelMode.car;
  LatLng? _pointFrom;
  String _pointFromLabel = '';
  LatLng? _pointTo;
  String _pointToLabel = '';
  RoutePickTarget _pickTarget = RoutePickTarget.none;
  bool _calculatingRoute = false;
  IkRedMeDistanceEstimate? _activeEstimate;

  // Meetmodus
  bool _measureMode = false;
  final List<LatLng> _measurePoints = [];

  String get placeQuery => _placeQuery;
  List<IkRedMePlace> get onlineSearchHits => _onlineSearchHits;
  bool get searchingOnline => _searchingOnline;
  Set<EmergencyPoiKind> get enabledPoiKinds => _enabledPoiKinds;
  IkRedMePlace? get selectedPlace => _selectedPlace;
  NlAlertItem? get highlightedNlAlert => _highlightedNlAlert;
  bool get distancePanelOpen => _distancePanelOpen;
  RouteTravelMode get travelMode => _travelMode;
  LatLng? get pointFrom => _pointFrom;
  String get pointFromLabel => _pointFromLabel;
  LatLng? get pointTo => _pointTo;
  String get pointToLabel => _pointToLabel;
  RoutePickTarget get pickTarget => _pickTarget;
  bool get calculatingRoute => _calculatingRoute;
  IkRedMeDistanceEstimate? get activeEstimate => _activeEstimate;
  bool get measureMode => _measureMode;
  List<LatLng> get measurePoints => _measurePoints;

  bool get hasClearableSelection =>
      _activeEstimate != null || _pointFrom != null || _pointTo != null;

  double get totalMeasuredMeters {
    if (_measurePoints.length < 2) return 0;
    var total = 0.0;
    for (var i = 0; i < _measurePoints.length - 1; i++) {
      total += _distanceCalc.as(
        LengthUnit.Meter,
        _measurePoints[i],
        _measurePoints[i + 1],
      );
    }
    return total;
  }

  List<IkRedMePlace> combinedSearchHits(List<IkRedMePlace> localPlaces) {
    final queryLower = _placeQuery.trim().toLowerCase();
    final localMatches = queryLower.isEmpty
        ? const <IkRedMePlace>[]
        : localPlaces.where((p) => p.matchesQuery(queryLower)).take(6).toList();
    return <IkRedMePlace>[
      ...localMatches,
      ..._onlineSearchHits.where(
        (online) => !localMatches.any(
          (l) => l.name.toLowerCase() == online.name.toLowerCase(),
        ),
      ),
    ].take(8).toList();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  void onSearchChanged(String value, {required bool isOffline}) {
    _placeQuery = value;
    _searchDebounce?.cancel();
    if (value.trim().length < 3 || isOffline) {
      _onlineSearchHits = const [];
      _searchingOnline = false;
      _notify();
      return;
    }
    _searchingOnline = true;
    _notify();
    _searchDebounce = Timer(const Duration(milliseconds: 300), () async {
      final hits = await _locationService.searchNetherlandsOnline(value);
      if (_disposed || _placeQuery.trim() != value.trim()) return;
      _onlineSearchHits = hits;
      _searchingOnline = false;
      _notify();
    });
  }

  void clearSearch() {
    _searchDebounce?.cancel();
    _placeQuery = '';
    _onlineSearchHits = const [];
    _searchingOnline = false;
    _notify();
  }

  void selectPlace(IkRedMePlace? place) {
    _selectedPlace = place;
    _notify();
  }

  void setHighlightedNlAlert(NlAlertItem? alert) {
    _highlightedNlAlert = alert;
    if (alert != null) {
      _selectedPlace = null;
    }
    _notify();
  }

  void togglePoiKind(EmergencyPoiKind kind, bool selected) {
    if (selected) {
      _enabledPoiKinds.add(kind);
    } else {
      _enabledPoiKinds.remove(kind);
    }
    _notify();
  }

  void toggleDistancePanel(bool open) {
    _distancePanelOpen = open;
    if (open) {
      _measureMode = false;
      _measurePoints.clear();
    } else {
      _pickTarget = RoutePickTarget.none;
    }
    _notify();
  }

  void toggleMeasureMode(bool enabled) {
    _measureMode = enabled;
    if (enabled) {
      _distancePanelOpen = false;
      _pickTarget = RoutePickTarget.none;
    } else {
      _measurePoints.clear();
    }
    _notify();
  }

  void addMeasurePoint(LatLng point) {
    _measurePoints.add(point);
    _notify();
  }

  void clearMeasurePoints() {
    _measurePoints.clear();
    _notify();
  }

  void setPickTarget(RoutePickTarget target) {
    _pickTarget = target;
    _notify();
  }

  void setTravelMode(RouteTravelMode mode) {
    _travelMode = mode;
    _notify();
  }

  void setPointFrom(LatLng point, String label) {
    _pointFrom = point;
    _pointFromLabel = label;
    _pickTarget = RoutePickTarget.none;
    _notify();
  }

  void setPointTo(LatLng point, String label) {
    _pointTo = point;
    _pointToLabel = label;
    _pickTarget = RoutePickTarget.none;
    _notify();
  }

  /// Vult het actieve A/B-doelpunt met een gekozen plaats of tik-coördinaat.
  void applyPickedPoint(LatLng point, String label) {
    if (_pickTarget == RoutePickTarget.from) {
      _pointFrom = point;
      _pointFromLabel = label;
    } else {
      _pointTo = point;
      _pointToLabel = label;
    }
    _pickTarget = RoutePickTarget.none;
    _placeQuery = '';
    _onlineSearchHits = const [];
    _notify();
  }

  void prepareRouteToPlace(IkRedMePlace place) {
    _distancePanelOpen = true;
    _measureMode = false;
    _measurePoints.clear();
    _selectedPlace = null;
    _pointTo = LatLng(place.lat, place.lng);
    _pointToLabel = place.name;
    _notify();
  }

  Future<IkRedMeDistanceEstimate?> calculateRoute({
    required bool allowOnline,
  }) async {
    final from = _pointFrom;
    final to = _pointTo;
    if (from == null || to == null) return null;

    _calculatingRoute = true;
    _notify();
    try {
      final estimate = await _locationService.calculateRoute(
        from: from,
        to: to,
        mode: _travelMode,
        fromLabel: _pointFromLabel.isEmpty ? 'Startpunt A' : _pointFromLabel,
        toLabel: _pointToLabel.isEmpty ? 'Bestemming B' : _pointToLabel,
        allowOnline: allowOnline,
      );
      if (_disposed) return null;
      _activeEstimate = estimate;
      _calculatingRoute = false;
      _notify();
      return estimate;
    } catch (_) {
      if (_disposed) return null;
      _calculatingRoute = false;
      _notify();
      return null;
    }
  }

  void clearEstimate() {
    _pointFrom = null;
    _pointTo = null;
    _pointFromLabel = '';
    _pointToLabel = '';
    _activeEstimate = null;
    _pickTarget = RoutePickTarget.none;
    _notify();
  }

  @override
  void dispose() {
    _disposed = true;
    _searchDebounce?.cancel();
    _locationService.dispose();
    super.dispose();
  }
}
