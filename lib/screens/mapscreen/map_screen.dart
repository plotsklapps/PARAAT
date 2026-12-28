import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../../constants/app_constants.dart';
import '../../modals/map_compass_modal.dart';
import '../../modals/map_legend_modal/map_legend_modal.dart';
import '../../modals/map_poi_detail_modal.dart';
import '../../modals/map_route_steps_modal/map_route_steps_modal.dart';
import '../../modals/nl_alert_detail_modal/nl_alert_detail_modal.dart';
import '../../modals/update_center_modal/update_center_modal.dart';
import '../../models/nl_alert.dart';
import '../../models/paraat_place.dart';
import '../../models/routing_models.dart';
import '../../services/location/compass_service.dart';
import '../../services/location/pdok_location_service.dart';
import '../../services/maps/map_download_service.dart';
import '../../services/maps/pmtiles_reader.dart';
import '../../services/maps/pmtiles_tile_provider.dart';
import '../../services/storage/paraat_storage.dart';
import '../../state/paraat_app_state.dart';
import '../../state/paraat_scope.dart';
import '../../utils/external_launcher.dart';
import '../../utils/ui_helpers.dart';
import '../../widgets/paraat_inline_loading_banner.dart';
import '../../widgets/paraat_loading_view.dart';
import 'widgets/basic_map_upgrade_banner.dart';
import 'widgets/distance_estimate_card.dart';
import 'widgets/map_compass_overlay.dart';
import 'widgets/map_filter_bar.dart';
import 'widgets/map_nl_alert_banner.dart';
import 'widgets/map_route_panel.dart';
import 'widgets/map_scale_bar.dart';
import 'widgets/map_search_bar.dart';
import 'widgets/map_search_results_card.dart';
import 'widgets/map_zoom_controls.dart';
import 'widgets/measure_distance_card.dart';
import 'widgets/selected_place_card.dart';

class MapScreen extends StatefulWidget {
  const MapScreen({super.key});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  final MapController _mapController = MapController();
  final TextEditingController _searchController = TextEditingController();
  final PdokLocationService _locationService = PdokLocationService();
  final MapDownloadService _mapDownloadService = MapDownloadService();
  final ParaatCompassService _compassService = ParaatCompassService();
  final Distance _distanceCalc = const Distance();

  ParaatStorageSource? _loadedStorage;
  int _loadedMapRevision = -1;
  PmtilesReader? _reader;
  PmtilesTileProvider? _tileProvider;
  bool _usingDownloadedPmtiles = false;
  bool _loadingMap = true;
  bool _isMapReady = false;
  String? _mapError;

  // Online PDOK BRT-Achtergrondkaart (Kadaster, gratis & officieel NL) of Offline PMTiles
  bool _forceOfflineMap = false;
  bool _dismissedBasicMapBanner = false;

  double _currentZoom = ParaatConstants.defaultMapZoom;
  double _mapRotation = 0;
  LatLng _currentCenter = const LatLng(
    ParaatConstants.defaultCenterLat,
    ParaatConstants.defaultCenterLng,
  );
  LatLngBounds? _visibleBounds;

  // Zoeken (lokaal + live PDOK Locatieserver NL)
  String _placeQuery = '';
  List<ParaatPlace> _onlineSearchHits = const [];
  bool _searchingOnline = false;
  Timer? _searchDebounce;
  final Set<EmergencyPoiKind> _enabledPoiKinds = EmergencyPoiKind.values
      .toSet();
  ParaatPlace? _selectedPlace;

  // Live GPS ("Waar ben ik nu?") & Kompas
  LatLng? _gpsPosition;
  double? _gpsAccuracyMeters;
  double? _gpsHeading;
  double? _deviceHeading;
  bool _locatingGps = false;
  bool _trackingGps = false;
  bool _followGps = false;
  String? _gpsStatusMessage;
  StreamSubscription<Position>? _gpsSub;
  StreamSubscription<double>? _compassSub;
  final ValueNotifier<ParaatCompassSnapshot> _compassSheetNotifier =
      ValueNotifier<ParaatCompassSnapshot>(const ParaatCompassSnapshot());

  double? get _effectiveHeading => _deviceHeading ?? _gpsHeading;

  void _syncCompassSheetState() {
    final targetBearing = (_gpsPosition != null && _pointTo != null)
        ? normalizeHeadingDegrees(
            _distanceCalc.bearing(_gpsPosition!, _pointTo!),
          )
        : null;
    final targetDistance = (_gpsPosition != null && _pointTo != null)
        ? _distanceCalc.as(LengthUnit.Meter, _gpsPosition!, _pointTo!)
        : null;

    _compassSheetNotifier.value = ParaatCompassSnapshot(
      deviceHeadingDegrees: _effectiveHeading,
      mapRotationDegrees: _mapRotation,
      gpsPosition: _gpsPosition,
      gpsAccuracyMeters: _gpsAccuracyMeters,
      locatingGps: _locatingGps,
      trackingGps: _trackingGps,
      gpsStatusMessage: _gpsStatusMessage,
      targetLabel: _pointToLabel.isEmpty ? null : _pointToLabel,
      targetBearingDegrees: targetBearing,
      targetDistanceMeters: targetDistance,
    );
  }

  @override
  void initState() {
    super.initState();
    _compassSub = _compassService.headingStream().listen((heading) {
      if (!mounted) return;
      setState(() => _deviceHeading = heading);
      _syncCompassSheetState();
    });
  }

  // A-naar-B Routeberekening (online via OpenRouteService, offline directe schatting)
  bool _distancePanelOpen = false;
  RouteTravelMode _travelMode = RouteTravelMode.car;
  LatLng? _pointFrom;
  String _pointFromLabel = '';
  LatLng? _pointTo;
  String _pointToLabel = '';
  RoutePickTarget _pickTarget = RoutePickTarget.none;
  bool _calculatingRoute = false;
  ParaatDistanceEstimate? _activeEstimate;

  // Vrij afstand meten over meerdere punten
  bool _measureMode = false;
  final List<LatLng> _measurePoints = [];
  NlAlertItem? _highlightedNlAlert;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final appState = ParaatScope.of(context);
    final library = appState.library;
    final updates = appState.updates;
    final navigation = appState.navigation;
    if (!identical(_loadedStorage, library.storage) ||
        _loadedMapRevision != updates.mapReloadRevision) {
      _loadedStorage = library.storage;
      _loadedMapRevision = updates.mapReloadRevision;
      unawaited(_loadPmtiles(appState));
    }

    final focused = navigation.focusedMapPlace;
    if (focused != null) {
      navigation.clearFocusedMapPlace();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _focusPlace(focused);
      });
    }

    final focusedAlert = navigation.focusedNlAlert;
    if (focusedAlert != null) {
      navigation.clearFocusedNlAlert();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _focusNlAlert(focusedAlert);
      });
    }
  }

  void _moveMapSafe(LatLng center, double zoom) {
    _currentCenter = center;
    _currentZoom = zoom;
    if (_isMapReady) {
      _mapController.move(center, zoom);
    }
  }

  void _focusNlAlert(NlAlertItem alert) {
    final center = alert.centerPoint;
    setState(() {
      _highlightedNlAlert = alert;
      _selectedPlace = null;
    });
    if (center == null) return;
    final onlinePdok = _isUsingOnlinePdok(ParaatScope.of(context));
    final maxZoom = onlinePdok
        ? 19.0
        : (_reader?.header.maxZoom.toDouble() ?? 13.0);
    final targetZoom = math.min(maxZoom, 12.2);
    setState(() {
      _moveMapSafe(center, targetZoom);
    });
  }

  Future<void> _loadPmtiles(ParaatAppState appState) async {
    final oldReader = _reader;
    setState(() {
      _loadingMap = true;
      _isMapReady = false;
      _mapError = null;
      _reader = null;
      _tileProvider = null;
      _usingDownloadedPmtiles = false;
    });
    await oldReader?.close();

    try {
      // 1. Gebruik eerst een lokaal gedownloade uitgebreide Nederland-kaart (GitHub Releases)
      final downloaded = await _mapDownloadService.openLocalDownloadedMap();
      if (downloaded != null) {
        try {
          final reader = await PmtilesReader.open(downloaded);
          if (!mounted) {
            await reader.close();
            return;
          }
          setState(() {
            _reader = reader;
            _tileProvider = PmtilesTileProvider(reader);
            _usingDownloadedPmtiles = true;
            _loadingMap = false;
          });
          return;
        } catch (_) {
          await downloaded.close();
        }
      }

      // 2. Fallback: ingebouwde offline kaart van Nederland
      final cfg = appState.library.manifest?.mapConfig;
      final path = cfg?.pmtilesPath ?? '04_Kaarten/nederland_offline.pmtiles';
      final raf = await appState.library.storage.openRandomAccess(path);
      final reader = await PmtilesReader.open(raf);
      if (!mounted) {
        await reader.close();
        return;
      }
      setState(() {
        _reader = reader;
        _tileProvider = PmtilesTileProvider(reader);
        _currentZoom = (cfg?.defaultZoom ?? reader.header.centerZoom.toDouble())
            .clamp(
              reader.header.minZoom.toDouble(),
              reader.header.maxZoom.toDouble(),
            );
        _currentCenter = LatLng(
          cfg?.centerLat ?? reader.header.centerLat,
          cfg?.centerLng ?? reader.header.centerLon,
        );
        _loadingMap = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingMap = false;
        _mapError = 'Kon offline kaartbestand niet laden: $e';
      });
    }
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    unawaited(_gpsSub?.cancel());
    unawaited(_compassSub?.cancel());
    _compassSheetNotifier.dispose();
    unawaited(_reader?.close());
    _locationService.dispose();
    _mapDownloadService.dispose();
    _searchController.dispose();
    _mapController.dispose();
    super.dispose();
  }

  bool _isUsingOnlinePdok(ParaatAppState appState) {
    return !_forceOfflineMap && appState.live.isOnline != false;
  }

  void _onSearchChanged(String value, ParaatAppState appState) {
    setState(() => _placeQuery = value);
    _searchDebounce?.cancel();
    if (value.trim().length < 3 || appState.live.isOnline == false) {
      setState(() {
        _onlineSearchHits = const [];
        _searchingOnline = false;
      });
      return;
    }
    setState(() => _searchingOnline = true);
    _searchDebounce = Timer(const Duration(milliseconds: 300), () async {
      final hits = await _locationService.searchNetherlandsOnline(value);
      if (!mounted || _placeQuery.trim() != value.trim()) return;
      setState(() {
        _onlineSearchHits = hits;
        _searchingOnline = false;
      });
    });
  }

  void _focusPlace(ParaatPlace place) {
    final appState = ParaatScope.of(context);
    final onlinePdok = _isUsingOnlinePdok(appState);
    final maxZ = onlinePdok
        ? 19.0
        : (_reader?.header.maxZoom.toDouble() ?? 9.0);
    final targetZoom = math.min(
      maxZ,
      math.max(_currentZoom, onlinePdok ? 14.0 : 8.5),
    );
    final target = LatLng(place.lat, place.lng);

    if (_pickTarget != RoutePickTarget.none) {
      final isFrom = _pickTarget == RoutePickTarget.from;
      setState(() {
        if (isFrom) {
          _pointFrom = target;
          _pointFromLabel = place.name;
        } else {
          _pointTo = target;
          _pointToLabel = place.name;
        }
        _pickTarget = RoutePickTarget.none;
        _placeQuery = '';
        _onlineSearchHits = const [];
        _searchController.clear();
      });
      _moveMapSafe(target, targetZoom);
      unawaited(_updateEstimate());
      return;
    }

    setState(() {
      _selectedPlace = place;
      _placeQuery = '';
      _onlineSearchHits = const [];
      _searchController.clear();
    });
    _moveMapSafe(target, targetZoom);
    if (place.isEmergencyPoi) {
      _openPoiDetailSheet(place);
    }
  }

  void _openPoiDetailSheet(ParaatPlace place) {
    unawaited(
      showMapPoiDetailSheet(
        context,
        place: place,
        gpsPosition: _gpsPosition,
        onCalculateDistance: (mode) {
          setState(() => _travelMode = mode);
          unawaited(_calculateDistanceToPlace(place));
        },
      ),
    );
  }

  Future<void> _setFromGps() async {
    final pos = await _locateMe(moveCamera: false);
    if (pos == null || !mounted) return;
    setState(() {
      _pointFrom = pos;
      _pointFromLabel = 'Mijn GPS-locatie';
      _pickTarget = RoutePickTarget.none;
    });
    await _updateEstimate();
  }

  Future<void> _calculateDistanceToPlace(ParaatPlace place) async {
    setState(() {
      _distancePanelOpen = true;
      _measureMode = false;
      _measurePoints.clear();
      _selectedPlace = null;
      _pointTo = LatLng(place.lat, place.lng);
      _pointToLabel = place.name;
    });

    if (_pointFrom == null) {
      if (_gpsPosition != null) {
        setState(() {
          _pointFrom = _gpsPosition;
          _pointFromLabel = 'Mijn GPS-locatie';
        });
      } else {
        final gps = await _locateMe(moveCamera: false, quiet: true);
        if (gps != null && mounted) {
          setState(() {
            _pointFrom = gps;
            _pointFromLabel = 'Mijn GPS-locatie';
          });
        } else if (mounted) {
          setState(() => _pickTarget = RoutePickTarget.from);
          showParaatSnackBar(
            context,
            'Kies startpunt (A) via de zoekbalk of tik op de kaart.',
          );
          return;
        }
      }
    }
    await _updateEstimate();
  }

  Future<void> _updateEstimate() async {
    final from = _pointFrom;
    final to = _pointTo;
    if (from == null || to == null) return;

    final appState = ParaatScope.of(context);
    setState(() => _calculatingRoute = true);
    try {
      final estimate = await _locationService.calculateRoute(
        from: from,
        to: to,
        mode: _travelMode,
        fromLabel: _pointFromLabel.isEmpty ? 'Startpunt A' : _pointFromLabel,
        toLabel: _pointToLabel.isEmpty ? 'Bestemming B' : _pointToLabel,
        allowOnline: _isUsingOnlinePdok(appState),
      );
      if (!mounted) return;
      setState(() {
        _activeEstimate = estimate;
        _calculatingRoute = false;
      });
      _syncCompassSheetState();
      _fitEstimateOnMap(estimate);
    } catch (_) {
      if (!mounted) return;
      setState(() => _calculatingRoute = false);
    }
  }

  void _fitEstimateOnMap(ParaatDistanceEstimate estimate) {
    if (!_isMapReady) return;
    final bounds = LatLngBounds.fromPoints(estimate.points);
    _mapController.fitCamera(
      CameraFit.bounds(
        bounds: bounds,
        padding: const EdgeInsets.fromLTRB(48, 220, 48, 170),
      ),
    );
  }

  void _clearEstimate() {
    setState(() {
      _pointFrom = null;
      _pointTo = null;
      _pointFromLabel = '';
      _pointToLabel = '';
      _activeEstimate = null;
      _pickTarget = RoutePickTarget.none;
    });
    _syncCompassSheetState();
  }

  void _openCompassSheet() {
    _syncCompassSheetState();
    unawaited(
      showMapCompassSheet(
        context,
        stateListenable: _compassSheetNotifier,
        onStartGps: _startLiveGpsTracking,
        onResetMapNorth: () {
          if (_isMapReady) {
            _mapController.rotate(0);
          }
          showParaatSnackBar(context, 'Kaart teruggezet op Noord.');
        },
      ),
    );
  }

  Future<bool> _ensureGpsPermission({bool quiet = false}) async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      const msg = 'GPS/Locatieservices staan uit op dit apparaat.';
      _gpsStatusMessage = msg;
      _syncCompassSheetState();
      if (!quiet && mounted) {
        showParaatSnackBar(context, msg);
      }
      return false;
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      const msg =
          'Locatietoestemming geweigerd. De kaart werkt ook zonder GPS.';
      _gpsStatusMessage = msg;
      _syncCompassSheetState();
      if (!quiet && mounted) {
        showParaatSnackBar(context, msg);
      }
      return false;
    }
    return true;
  }

  void _applyGpsPosition(Position pos, {required bool moveCamera}) {
    final point = LatLng(pos.latitude, pos.longitude);
    final movingHeading =
        (pos.speed >= 0.6 && pos.heading >= 0 && pos.heading <= 360)
        ? normalizeHeadingDegrees(pos.heading)
        : null;
    setState(() {
      _gpsPosition = point;
      _gpsAccuracyMeters = pos.accuracy > 0 ? pos.accuracy : null;
      if (movingHeading != null) {
        _gpsHeading = movingHeading;
      }
    });
    if (mounted) {
      ParaatScope.read(context).location
          .updateLocation(pos.latitude, pos.longitude);
    }
    _syncCompassSheetState();
    if (moveCamera && mounted) {
      final onlinePdok = _isUsingOnlinePdok(ParaatScope.of(context));
      final maxZ = onlinePdok
          ? 19.0
          : (_reader?.header.maxZoom.toDouble() ?? 9.0);
      final targetZoom = math.min(
        maxZ,
        math.max(_currentZoom, onlinePdok ? 15.5 : 8.5),
      );
      _moveMapSafe(point, targetZoom);
    }
  }

  Future<void> _toggleOrRecenterGps() async {
    if (_trackingGps) {
      if (!_followGps && _gpsPosition != null) {
        setState(() => _followGps = true);
        final onlinePdok = _isUsingOnlinePdok(ParaatScope.of(context));
        final maxZ = onlinePdok
            ? 19.0
            : (_reader?.header.maxZoom.toDouble() ?? 9.0);
        _moveMapSafe(
          _gpsPosition!,
          math.min(maxZ, math.max(_currentZoom, onlinePdok ? 15.5 : 8.5)),
        );
        return;
      }
      await _stopLiveGpsTracking();
      return;
    }
    await _startLiveGpsTracking();
  }

  Future<void> _startLiveGpsTracking() async {
    setState(() {
      _locatingGps = true;
      _gpsStatusMessage = null;
    });
    _syncCompassSheetState();
    try {
      if (!await _ensureGpsPermission()) return;

      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 12),
        ),
      );
      if (!mounted) return;
      _applyGpsPosition(pos, moveCamera: true);

      await _gpsSub?.cancel();
      _gpsSub =
          Geolocator.getPositionStream(
            locationSettings: const LocationSettings(
              accuracy: LocationAccuracy.high,
              distanceFilter: 3,
            ),
          ).listen(
            (update) {
              if (!mounted) return;
              _applyGpsPosition(update, moveCamera: _followGps);
            },
            onError: (_) {
              // Houd laatst bekende GPS-positie zichtbaar bij tijdelijk wegvallen signaal.
            },
          );

      if (!mounted) return;
      setState(() {
        _trackingGps = true;
        _followGps = true;
        _gpsStatusMessage = null;
      });
      _syncCompassSheetState();
      showParaatSnackBar(
        context,
        'Live GPS actief — je positie en looprichting bewegen mee op de kaart.',
      );
    } catch (_) {
      const msg =
          'Kon GPS-locatie niet bepalen (buiten ontvangst of geen GPS-ontvanger).';
      _gpsStatusMessage = msg;
      _syncCompassSheetState();
      if (mounted) {
        showParaatSnackBar(context, msg);
      }
    } finally {
      if (mounted) {
        setState(() => _locatingGps = false);
        _syncCompassSheetState();
      }
    }
  }

  Future<void> _stopLiveGpsTracking() async {
    await _gpsSub?.cancel();
    _gpsSub = null;
    if (!mounted) return;
    setState(() {
      _trackingGps = false;
      _followGps = false;
      _gpsStatusMessage = null;
    });
    _syncCompassSheetState();
    showParaatSnackBar(context, 'Live GPS-volgen gestopt.');
  }

  Future<LatLng?> _locateMe({
    bool moveCamera = true,
    bool quiet = false,
  }) async {
    setState(() {
      _locatingGps = true;
      _gpsStatusMessage = null;
    });
    _syncCompassSheetState();
    try {
      if (!await _ensureGpsPermission(quiet: quiet)) return null;

      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 12),
        ),
      );
      if (!mounted) return null;
      _applyGpsPosition(pos, moveCamera: moveCamera);
      if (!quiet) {
        showParaatSnackBar(
          context,
          'GPS-positie gevonden (${pos.latitude.toStringAsFixed(4)}, ${pos.longitude.toStringAsFixed(4)})',
        );
      }
      return LatLng(pos.latitude, pos.longitude);
    } catch (_) {
      const msg =
          'Kon GPS-locatie niet bepalen (buiten ontvangst of geen GPS-ontvanger).';
      _gpsStatusMessage = msg;
      _syncCompassSheetState();
      if (!quiet && mounted) {
        showParaatSnackBar(context, msg);
      }
      return null;
    } finally {
      if (mounted) {
        setState(() => _locatingGps = false);
        _syncCompassSheetState();
      }
    }
  }

  double _totalMeasuredMeters() {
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

  List<Marker> _buildMarkers(
    List<ParaatPlace> emergencyPois,
    ColorScheme scheme,
  ) {
    final bounds = _visibleBounds;
    final singleCategoryFocused = _enabledPoiKinds.length == 1;
    final maxMarkersOnScreen = _currentZoom >= 12.0
        ? 350
        : (_currentZoom >= 9.5 ? 200 : 120);

    final displayedPois = <ParaatPlace>[];
    for (final place in emergencyPois) {
      final kind = place.emergencyKind;
      if (kind == null || !_enabledPoiKinds.contains(kind)) continue;
      if (!singleCategoryFocused && _currentZoom < kind.minOverviewZoom) {
        continue;
      }
      if (bounds != null && !bounds.contains(LatLng(place.lat, place.lng))) {
        continue;
      }
      displayedPois.add(place);
      if (displayedPois.length >= maxMarkersOnScreen) break;
    }

    return <Marker>[
      for (final place in displayedPois)
        Marker(
          point: LatLng(place.lat, place.lng),
          width: _selectedPlace == place ? 42 : (_currentZoom >= 11 ? 34 : 28),
          height: _selectedPlace == place ? 42 : (_currentZoom >= 11 ? 34 : 28),
          child: GestureDetector(
            onTap: () {
              if (_pickTarget != RoutePickTarget.none) {
                _focusPlace(place);
              } else {
                setState(() => _selectedPlace = place);
                _openPoiDetailSheet(place);
              }
            },
            child: Tooltip(
              message: '${place.name} (${place.kindLabel})',
              child: Container(
                decoration: BoxDecoration(
                  color: place.kindColorFor(scheme),
                  shape: BoxShape.circle,
                  border: Border.all(color: scheme.surface, width: 2),
                  boxShadow: [
                    BoxShadow(
                      color: scheme.shadow.withValues(alpha: 0.45),
                      blurRadius: 4,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Icon(
                  place.kindIcon,
                  size: _selectedPlace == place
                      ? 22
                      : (_currentZoom >= 11 ? 18 : 14),
                  color: scheme.onPrimary,
                ),
              ),
            ),
          ),
        ),
      if (_pointFrom != null)
        _buildPinMarker(_pointFrom!, 'A', paraatSuccessColor(scheme), scheme),
      if (_pointTo != null)
        _buildPinMarker(_pointTo!, 'B', scheme.primary, scheme),
      if (_gpsPosition != null)
        Marker(
          point: _gpsPosition!,
          width: 56,
          height: 56,
          child: LiveGpsMarkerWidget(headingDegrees: _effectiveHeading),
        ),
      for (var i = 0; i < _measurePoints.length; i++)
        Marker(
          point: _measurePoints[i],
          width: 24,
          height: 24,
          child: Container(
            decoration: BoxDecoration(
              color: scheme.primary,
              shape: BoxShape.circle,
              border: Border.all(color: scheme.surface, width: 2),
            ),
            child: Center(
              child: Text(
                '${i + 1}',
                style: TextStyle(
                  color: scheme.onPrimary,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ),
    ];
  }

  Marker _buildPinMarker(
    LatLng point,
    String letter,
    Color color,
    ColorScheme scheme,
  ) {
    return Marker(
      point: point,
      width: 36,
      height: 36,
      child: Container(
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(color: scheme.surface, width: 2.5),
          boxShadow: [
            BoxShadow(
              color: scheme.shadow.withValues(alpha: 0.54),
              blurRadius: 4,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Center(
          child: Text(
            letter,
            style: TextStyle(
              color: scheme.onPrimary,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
      ),
    );
  }

  void _handleMapTap(LatLng latLng) {
    if (_pickTarget != RoutePickTarget.none) {
      final coordLabel =
          '${latLng.latitude.toStringAsFixed(3)}, ${latLng.longitude.toStringAsFixed(3)}';
      final isFrom = _pickTarget == RoutePickTarget.from;
      setState(() {
        if (isFrom) {
          _pointFrom = latLng;
          _pointFromLabel = coordLabel;
        } else {
          _pointTo = latLng;
          _pointToLabel = coordLabel;
        }
        _pickTarget = RoutePickTarget.none;
      });
      unawaited(_updateEstimate());
    } else if (_measureMode) {
      setState(() => _measurePoints.add(latLng));
    } else if (_selectedPlace != null) {
      setState(() => _selectedPlace = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final appState = ParaatScope.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    if (_loadingMap) {
      return const ParaatLoadingView(message: 'Kaart van Nederland openen...');
    }

    if (_mapError != null || _tileProvider == null || _reader == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.map_outlined, size: 52, color: scheme.error),
              const SizedBox(height: 12),
              Text(
                _mapError ?? 'Geen offline kaart beschikbaar.',
                textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: () => _loadPmtiles(appState),
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Opnieuw proberen'),
              ),
            ],
          ),
        ),
      );
    }

    final onlinePdok = _isUsingOnlinePdok(appState);
    final minZoom = _reader!.header.minZoom.toDouble();
    final maxZoom = onlinePdok ? 19.0 : _reader!.header.maxZoom.toDouble();

    final queryLower = _placeQuery.trim().toLowerCase();
    final localMatches = queryLower.isEmpty
        ? const <ParaatPlace>[]
        : appState.library.places
              .where((p) => p.matchesQuery(queryLower))
              .take(6)
              .toList();
    final combinedSearchHits = <ParaatPlace>[
      ...localMatches,
      ..._onlineSearchHits.where(
        (online) => !localMatches.any(
          (l) => l.name.toLowerCase() == online.name.toLowerCase(),
        ),
      ),
    ].take(8).toList();

    final visibleMarkers = _buildMarkers(
      appState.library.emergencyPois,
      scheme,
    );
    final nlAlertPolygons = <Polygon>[
      for (final alert in {
        ...appState.live.activeNlAlerts,
        ?_highlightedNlAlert,
      })
        if (alert.polygon.length >= 3)
          Polygon(
            points: alert.polygon,
            color: scheme.error.withValues(alpha: 0.24),
            borderColor: scheme.error,
            borderStrokeWidth: 2.5,
          ),
    ];
    final scaleBar = computeMapScaleBar(
      latitude: _currentCenter.latitude,
      zoom: _currentZoom,
    );
    final hasRouteCard = _activeEstimate != null && !_measureMode;
    final hasBottomCard =
        _selectedPlace != null || _measureMode || hasRouteCard;
    final bottomOverlayOffset = hasRouteCard
        ? 162.0
        : (hasBottomCard ? 128.0 : 20.0);
    final targetBearing = (_gpsPosition != null && _pointTo != null)
        ? normalizeHeadingDegrees(
            _distanceCalc.bearing(_gpsPosition!, _pointTo!),
          )
        : null;
    final targetDistance = (_gpsPosition != null && _pointTo != null)
        ? _distanceCalc.as(LengthUnit.Meter, _gpsPosition!, _pointTo!)
        : null;

    return Stack(
      children: [
        FlutterMap(
          mapController: _mapController,
          options: MapOptions(
            initialCenter: _currentCenter,
            initialZoom: _currentZoom,
            minZoom: minZoom,
            maxZoom: maxZoom,
            backgroundColor: scheme.surfaceContainerLowest,
            onMapReady: () {
              _isMapReady = true;
              _mapController.move(_currentCenter, _currentZoom);
            },
            onPositionChanged: (camera, hasGesture) {
              setState(() {
                _currentZoom = camera.zoom;
                _currentCenter = camera.center;
                _visibleBounds = camera.visibleBounds;
                _mapRotation = camera.rotation;
                if (hasGesture && _followGps) {
                  _followGps = false;
                }
              });
              _syncCompassSheetState();
            },
            onTap: (_, latLng) => _handleMapTap(latLng),
          ),
          children: [
            // Basis: lokale offline PMTiles kaart van Nederland (altijd geladen als onderlaag)
            TileLayer(
              urlTemplate: 'pmtiles://{z}/{x}/{y}',
              tileProvider: _tileProvider!,
              minZoom: minZoom,
              maxZoom: _reader!.header.maxZoom.toDouble(),
              minNativeZoom: _reader!.header.minZoom,
              maxNativeZoom: _reader!.header.maxZoom,
            ),
            // Wanneer online (en niet geforceerd offline): officiële Kadaster PDOK BRT-Achtergrondkaart
            if (onlinePdok)
              TileLayer(
                urlTemplate: ParaatConstants.pdokBrtTileUrl,
                userAgentPackageName: ParaatConstants.packageName,
                minZoom: minZoom,
                maxZoom: 19,
              ),
            if (nlAlertPolygons.isNotEmpty)
              PolygonLayer(polygons: nlAlertPolygons),
            if (_gpsPosition != null && _gpsAccuracyMeters != null)
              CircleLayer(
                circles: [
                  CircleMarker(
                    point: _gpsPosition!,
                    radius: _gpsAccuracyMeters!.clamp(6.0, 250.0),
                    useRadiusInMeter: true,
                    color: scheme.tertiary.withValues(alpha: 0.16),
                    borderColor: scheme.tertiary.withValues(alpha: 0.45),
                    borderStrokeWidth: 1.5,
                  ),
                ],
              ),
            if (_activeEstimate != null && _activeEstimate!.points.length >= 2)
              PolylineLayer(
                polylines: [
                  Polyline(
                    points: _activeEstimate!.points,
                    color: _activeEstimate!.isOfflineFallback
                        ? scheme.onSecondaryContainer
                        : scheme.onPrimaryContainer,
                    strokeWidth: 9,
                  ),
                  Polyline(
                    points: _activeEstimate!.points,
                    color: _activeEstimate!.isOfflineFallback
                        ? scheme.secondary
                        : scheme.primary,
                    strokeWidth: 5,
                  ),
                ],
              ),
            if (_measurePoints.length >= 2)
              PolylineLayer(
                polylines: [
                  Polyline(
                    points: _measurePoints,
                    color: scheme.tertiary,
                    strokeWidth: 4,
                  ),
                ],
              ),
            MarkerLayer(markers: visibleMarkers),
          ],
        ),

        // Bovenste zoekbalk, filters & A→B afstands-/tijdberekening
        Positioned(
          top: 10,
          left: 12,
          right: 12,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  MapSearchBar(
                    controller: _searchController,
                    pickTarget: _pickTarget,
                    onlinePdok: onlinePdok,
                    searchingOnline: _searchingOnline,
                    hasQuery: _placeQuery.isNotEmpty,
                    onChanged: (v) => _onSearchChanged(v, appState),
                    onClear: () {
                      _searchController.clear();
                      setState(() {
                        _placeQuery = '';
                        _onlineSearchHits = const [];
                        _searchingOnline = false;
                      });
                    },
                  ),
                  const SizedBox(height: 8),
                  MapFilterBar(
                    locatingGps: _locatingGps,
                    trackingGps: _trackingGps,
                    distancePanelOpen: _distancePanelOpen,
                    onlinePdok: onlinePdok,
                    usingDownloadedPmtiles: _usingDownloadedPmtiles,
                    enabledPoiKinds: _enabledPoiKinds,
                    measureMode: _measureMode,
                    onToggleGps: _toggleOrRecenterGps,
                    onToggleDistancePanel: (v) {
                      setState(() {
                        _distancePanelOpen = v;
                        if (v) {
                          _measureMode = false;
                          _measurePoints.clear();
                        } else {
                          _pickTarget = RoutePickTarget.none;
                        }
                      });
                    },
                    onToggleOfflineMap: () {
                      setState(() {
                        _forceOfflineMap = !_forceOfflineMap;
                        if (!_isUsingOnlinePdok(appState) &&
                            _currentZoom > _reader!.header.maxZoom) {
                          _moveMapSafe(
                            _currentCenter,
                            _reader!.header.maxZoom.toDouble(),
                          );
                        }
                      });
                    },
                    onTogglePoiKind: (kind, selected) => setState(() {
                      if (selected) {
                        _enabledPoiKinds.add(kind);
                      } else {
                        _enabledPoiKinds.remove(kind);
                      }
                    }),
                    onToggleMeasureMode: (v) {
                      setState(() {
                        _measureMode = v;
                        if (v) {
                          _distancePanelOpen = false;
                          _pickTarget = RoutePickTarget.none;
                        } else {
                          _measurePoints.clear();
                        }
                      });
                    },
                    onOpenLegend: () => showMapLegendModal(context),
                  ),
                  if (_highlightedNlAlert != null) ...[
                    const SizedBox(height: 8),
                    MapNlAlertBanner(
                      alert: _highlightedNlAlert!,
                      onTap: () => showNlAlertDetailModal(
                        context,
                        alert: _highlightedNlAlert!,
                        allAlerts: appState.live.recentNlAlerts,
                        places: appState.library.places,
                      ),
                      onDismiss: () =>
                          setState(() => _highlightedNlAlert = null),
                    ),
                  ],
                  if (!onlinePdok &&
                      !_usingDownloadedPmtiles &&
                      !_dismissedBasicMapBanner &&
                      !_distancePanelOpen &&
                      combinedSearchHits.isEmpty) ...[
                    const SizedBox(height: 8),
                    BasicMapUpgradeBanner(
                      onDownload: () => showParaatUpdateCenterSheet(context),
                      onDismiss: () =>
                          setState(() => _dismissedBasicMapBanner = true),
                    ),
                  ],
                  if (_searchingOnline && combinedSearchHits.isEmpty) ...[
                    const SizedBox(height: 6),
                    const ParaatInlineLoadingBanner(
                      message: 'Adressen zoeken via PDOK...',
                    ),
                  ],
                  if (combinedSearchHits.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    MapSearchResultsCard(
                      hits: combinedSearchHits,
                      onSelectPlace: _focusPlace,
                    ),
                  ],
                  if (_distancePanelOpen) ...[
                    const SizedBox(height: 8),
                    MapRoutePanel(
                      pickTarget: _pickTarget,
                      fromLabel: _pointFromLabel,
                      toLabel: _pointToLabel,
                      travelMode: _travelMode,
                      locatingGps: _locatingGps,
                      calculatingRoute: _calculatingRoute,
                      hasClearableSelection:
                          _activeEstimate != null ||
                          _pointFrom != null ||
                          _pointTo != null,
                      onPickFrom: () {
                        setState(() => _pickTarget = RoutePickTarget.from);
                        showParaatSnackBar(
                          context,
                          'Zoek startpunt A of tik op de kaart.',
                        );
                      },
                      onPickTo: () {
                        setState(() => _pickTarget = RoutePickTarget.to);
                        showParaatSnackBar(
                          context,
                          'Zoek bestemming B of tik op de kaart.',
                        );
                      },
                      onUseGpsAsFrom: _setFromGps,
                      onModeChanged: (mode) {
                        setState(() => _travelMode = mode);
                        unawaited(_updateEstimate());
                      },
                      onClear: _clearEstimate,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),

        // Rechter kaartbediening (Waar ben ik nu / GPS, zoom, reset)
        Positioned(
          right: 12,
          bottom: bottomOverlayOffset + 4,
          child: MapZoomControls(
            locatingGps: _locatingGps,
            trackingGps: _trackingGps,
            followingGps: _followGps,
            onLocateGps: _toggleOrRecenterGps,
            onZoomIn: () => _moveMapSafe(
              _currentCenter,
              math.min(maxZoom, _currentZoom + 1),
            ),
            onZoomOut: () => _moveMapSafe(
              _currentCenter,
              math.max(minZoom, _currentZoom - 1),
            ),
            onCenterNetherlands: () {
              final cfg = appState.library.manifest?.mapConfig;
              setState(() => _followGps = false);
              _moveMapSafe(
                LatLng(
                  cfg?.centerLat ?? ParaatConstants.defaultCenterLat,
                  cfg?.centerLng ?? ParaatConstants.defaultCenterLng,
                ),
                cfg?.defaultZoom ?? ParaatConstants.defaultMapZoom,
              );
            },
          ),
        ),

        // Kompas & schaalbalk linksonder
        Positioned(
          left: 12,
          bottom: bottomOverlayOffset,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              MapCompassOverlay(
                deviceHeadingDegrees: _effectiveHeading,
                mapRotationDegrees: _mapRotation,
                targetBearingDegrees: targetBearing,
                targetDistanceMeters: targetDistance,
                onTap: _openCompassSheet,
              ),
              const SizedBox(height: 8),
              MapScaleBar(
                label: scaleBar.label,
                widthPx: scaleBar.widthPx,
                onTapAttribution: () => showMapLegendModal(context),
              ),
            ],
          ),
        ),

        // Onderste infokaart: Route (+ Noodkompas / Stappen / Nav-app) / Meten / Locatie
        if (hasRouteCard)
          Positioned(
            left: 12,
            right: 12,
            bottom: 14,
            child: DistanceEstimateCard(
              estimate: _activeEstimate!,
              onOpenCompass: _openCompassSheet,
              onOpenSteps: () => showMapRouteStepsModal(
                context,
                estimate: _activeEstimate!,
                onOpenCompass: _openCompassSheet,
              ),
              onOpenExternalNav: () => launchExternalNavigation(
                context,
                lat: _activeEstimate!.destination.latitude,
                lng: _activeEstimate!.destination.longitude,
                label: _activeEstimate!.toLabel,
              ),
              onClose: _clearEstimate,
            ),
          )
        else if (_measureMode)
          Positioned(
            left: 12,
            right: 12,
            bottom: 14,
            child: MeasureDistanceCard(
              pointCount: _measurePoints.length,
              totalMeters: _totalMeasuredMeters(),
              onClear: () => setState(_measurePoints.clear),
            ),
          )
        else if (_selectedPlace != null)
          Positioned(
            left: 12,
            right: 12,
            bottom: 14,
            child: SelectedPlaceCard(
              place: _selectedPlace!,
              onCalculateDistance: () =>
                  _calculateDistanceToPlace(_selectedPlace!),
              onClose: () => setState(() => _selectedPlace = null),
            ),
          ),
      ],
    );
  }
}
