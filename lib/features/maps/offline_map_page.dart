import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_state.dart';
import '../../core/constants/app_constants.dart';
import '../../core/maps/map_download_service.dart';
import '../../core/maps/pmtiles_reader.dart';
import '../../core/maps/pmtiles_tile_provider.dart';
import '../../core/models/paraat_models.dart';
import '../../core/models/routing_models.dart';
import '../../core/services/compass_service.dart';
import '../../core/services/live_gov_service.dart';
import '../../core/services/pdok_location_service.dart';
import '../../core/storage/paraat_storage.dart';
import '../../core/utils/external_launcher.dart';
import '../../core/widgets/paraat_common_widgets.dart';
import '../updates/update_center_sheet.dart';
import 'widgets/map_compass_sheet.dart';
import 'widgets/map_compass_widget.dart';
import 'widgets/map_legend_sheet.dart';
import 'widgets/map_overlays.dart';
import 'widgets/map_poi_detail_sheet.dart';
import 'widgets/map_route_panel.dart';
import 'widgets/map_route_steps_sheet.dart';

class OfflineMapPage extends StatefulWidget {
  const OfflineMapPage({super.key});

  @override
  State<OfflineMapPage> createState() => _OfflineMapPageState();
}

class _OfflineMapPageState extends State<OfflineMapPage> {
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
    if (!identical(_loadedStorage, appState.storage) ||
        _loadedMapRevision != appState.mapReloadRevision) {
      _loadedStorage = appState.storage;
      _loadedMapRevision = appState.mapReloadRevision;
      unawaited(_loadPmtiles(appState));
    }

    final focused = appState.focusedMapPlace;
    if (focused != null) {
      appState.clearFocusedMapPlace();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _focusPlace(focused);
      });
    }

    final focusedAlert = appState.focusedNlAlert;
    if (focusedAlert != null) {
      appState.clearFocusedNlAlert();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _focusNlAlert(focusedAlert);
      });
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
    _mapController.move(center, targetZoom);
    setState(() {
      _currentCenter = center;
      _currentZoom = targetZoom;
    });
  }

  Future<void> _loadPmtiles(ParaatAppState appState) async {
    final oldReader = _reader;
    setState(() {
      _loadingMap = true;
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
      final cfg = appState.manifest?.mapConfig;
      final path = cfg?.pmtilesPath ?? '04_Kaarten/nederland_offline.pmtiles';
      final raf = await appState.storage.openRandomAccess(path);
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
    return !_forceOfflineMap && appState.isOnline != false;
  }

  void _onSearchChanged(String value, ParaatAppState appState) {
    setState(() => _placeQuery = value);
    _searchDebounce?.cancel();
    if (value.trim().length < 3 || appState.isOnline == false) {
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
      _mapController.move(target, targetZoom);
      unawaited(_updateEstimate());
      return;
    }

    setState(() {
      _selectedPlace = place;
      _placeQuery = '';
      _onlineSearchHits = const [];
      _searchController.clear();
    });
    _mapController.move(target, targetZoom);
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
          _mapController.rotate(0);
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
      ParaatScope.of(context).updateGpsLocation(pos.latitude, pos.longitude);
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
      _mapController.move(point, targetZoom);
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
        _mapController.move(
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
        : appState.places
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

    final visibleMarkers = _buildMarkers(appState.emergencyPois, scheme);
    final nlAlertPolygons = <Polygon>[
      for (final alert in {...appState.activeNlAlerts, ?_highlightedNlAlert})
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
                  Material(
                    elevation: 4,
                    borderRadius: BorderRadius.circular(14),
                    color: scheme.surfaceContainerHigh,
                    child: TextField(
                      controller: _searchController,
                      onChanged: (v) => _onSearchChanged(v, appState),
                      decoration: InputDecoration(
                        hintText: _pickTarget == RoutePickTarget.from
                            ? 'Zoek startpunt A (of tik op de kaart)...'
                            : (_pickTarget == RoutePickTarget.to
                                  ? 'Zoek bestemming B (of tik op de kaart)...'
                                  : (onlinePdok
                                        ? 'Zoek adres, postcode, stad of ziekenhuis (PDOK)...'
                                        : 'Zoek stad of noodlocatie (offline)...')),
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffixIcon: _searchingOnline
                            ? const Padding(
                                padding: EdgeInsets.all(14),
                                child: ParaatButtonSpinner(size: 18),
                              )
                            : (_placeQuery.isNotEmpty
                                  ? IconButton(
                                      onPressed: () {
                                        _searchController.clear();
                                        setState(() {
                                          _placeQuery = '';
                                          _onlineSearchHits = const [];
                                          _searchingOnline = false;
                                        });
                                      },
                                      icon: const Icon(Icons.close_rounded),
                                    )
                                  : null),
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 14,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  _buildFilterChipBar(appState, onlinePdok),
                  if (_highlightedNlAlert != null) ...[
                    const SizedBox(height: 8),
                    Card(
                      elevation: 4,
                      color: scheme.error,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: Icon(
                                Icons.campaign_rounded,
                                size: 18,
                                color: scheme.onError,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _highlightedNlAlert!.dutchMessage,
                                maxLines: 3,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: scheme.onError,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              tooltip: 'Sluit NL-Alert melding',
                              onPressed: () =>
                                  setState(() => _highlightedNlAlert = null),
                              icon: Icon(
                                Icons.close_rounded,
                                size: 18,
                                color: scheme.onError,
                              ),
                            ),
                          ],
                        ),
                      ),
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
                    const Material(
                      elevation: 4,
                      borderRadius: BorderRadius.all(Radius.circular(12)),
                      child: ParaatInlineLoadingBanner(
                        message: 'Adressen zoeken via PDOK...',
                      ),
                    ),
                  ],
                  if (combinedSearchHits.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Material(
                      elevation: 6,
                      borderRadius: BorderRadius.circular(14),
                      color: scheme.surfaceContainer,
                      child: ListView.separated(
                        shrinkWrap: true,
                        padding: EdgeInsets.zero,
                        itemCount: combinedSearchHits.length,
                        separatorBuilder: (_, _) => const Divider(height: 1),
                        itemBuilder: (context, index) {
                          final place = combinedSearchHits[index];
                          return ListTile(
                            dense: true,
                            leading: Icon(
                              place.kindIcon,
                              color: place.kindColorFor(scheme),
                            ),
                            title: Text(
                              place.name,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: Text(place.subtitle),
                            onTap: () => _focusPlace(place),
                          );
                        },
                      ),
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
          child: MapControlsOverlay(
            locatingGps: _locatingGps,
            trackingGps: _trackingGps,
            followingGps: _followGps,
            onLocateGps: _toggleOrRecenterGps,
            onZoomIn: () => _mapController.move(
              _currentCenter,
              math.min(maxZoom, _currentZoom + 1),
            ),
            onZoomOut: () => _mapController.move(
              _currentCenter,
              math.max(minZoom, _currentZoom - 1),
            ),
            onCenterNetherlands: () {
              final cfg = appState.manifest?.mapConfig;
              setState(() => _followGps = false);
              _mapController.move(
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
                onTapAttribution: () => showMapLegendSheet(context),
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
            child: DistanceEstimateBottomCard(
              estimate: _activeEstimate!,
              onOpenCompass: _openCompassSheet,
              onOpenSteps: () => showMapRouteStepsSheet(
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
            child: MeasureDistanceBottomCard(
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
            child: SelectedPlaceBottomCard(
              place: _selectedPlace!,
              onCalculateDistance: () =>
                  _calculateDistanceToPlace(_selectedPlace!),
              onClose: () => setState(() => _selectedPlace = null),
            ),
          ),
      ],
    );
  }

  Widget _buildFilterChipBar(ParaatAppState appState, bool onlinePdok) {
    final scheme = Theme.of(context).colorScheme;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          FilterChip(
            avatar: _locatingGps
                ? const ParaatButtonSpinner(size: 14, strokeWidth: 2)
                : Icon(
                    _trackingGps
                        ? Icons.gps_fixed_rounded
                        : Icons.my_location_rounded,
                    size: 16,
                  ),
            label: Text(
              _locatingGps
                  ? 'GPS ophalen...'
                  : (_trackingGps ? 'Live GPS aan' : 'Waar ben ik nu?'),
            ),
            selected: _trackingGps,
            onSelected: _locatingGps ? null : (_) => _toggleOrRecenterGps(),
          ),
          const SizedBox(width: 6),
          FilterChip(
            avatar: const Icon(Icons.route_rounded, size: 16),
            label: const Text('Route A→B'),
            selected: _distancePanelOpen,
            onSelected: (v) {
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
          ),
          const SizedBox(width: 6),
          FilterChip(
            avatar: Icon(
              onlinePdok ? Icons.public_rounded : Icons.offline_pin_rounded,
              size: 16,
            ),
            label: Text(
              onlinePdok
                  ? 'Kadaster Online'
                  : (_usingDownloadedPmtiles ? 'Offline NL' : 'Offline basis'),
            ),
            selected: !onlinePdok,
            onSelected: (_) {
              setState(() {
                _forceOfflineMap = !_forceOfflineMap;
                if (!_isUsingOnlinePdok(appState) &&
                    _currentZoom > _reader!.header.maxZoom) {
                  _mapController.move(
                    _currentCenter,
                    _reader!.header.maxZoom.toDouble(),
                  );
                }
              });
            },
          ),
          for (final kind in EmergencyPoiKind.values) ...[
            const SizedBox(width: 6),
            FilterChip(
              avatar: Icon(kind.icon, size: 16, color: kind.colorFor(scheme)),
              label: Text(kind.filterLabel),
              selected: _enabledPoiKinds.contains(kind),
              onSelected: (selected) => setState(() {
                if (selected) {
                  _enabledPoiKinds.add(kind);
                } else {
                  _enabledPoiKinds.remove(kind);
                }
              }),
            ),
          ],
          const SizedBox(width: 6),
          FilterChip(
            avatar: const Icon(Icons.straighten_rounded, size: 16),
            label: const Text('Meten'),
            selected: _measureMode,
            onSelected: (v) {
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
          ),
          const SizedBox(width: 6),
          ActionChip(
            avatar: const Icon(Icons.layers_rounded, size: 16),
            label: const Text('Legenda'),
            onPressed: () => showMapLegendSheet(context),
          ),
        ],
      ),
    );
  }
}
