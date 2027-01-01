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
import '../../models/ikredme_place.dart';
import '../../models/nl_alert.dart';
import '../../models/routing_models.dart';
import '../../services/location/compass_service.dart';
import '../../services/maps/map_download_service.dart';
import '../../services/maps/pmtiles_reader.dart';
import '../../services/maps/pmtiles_tile_provider.dart';
import '../../services/storage/ikredme_storage.dart';
import '../../state/ikredme_app_state.dart';
import '../../state/ikredme_scope.dart';
import '../../utils/external_launcher.dart';
import '../../utils/ui_helpers.dart';
import '../../widgets/ikredme_inline_loading_banner.dart';
import '../../widgets/ikredme_loading_view.dart';
import 'map_marker_builder.dart';
import 'map_route_controller.dart';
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
  final MapRouteController _route = MapRouteController();
  final MapDownloadService _mapDownloadService = MapDownloadService();
  final IkRedMeCompassService _compassService = IkRedMeCompassService();
  final Distance _distanceCalc = const Distance();

  IkRedMeStorageSource? _loadedStorage;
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

  double _currentZoom = IkRedMeConstants.defaultMapZoom;
  double _mapRotation = 0;
  LatLng _currentCenter = const LatLng(
    IkRedMeConstants.defaultCenterLat,
    IkRedMeConstants.defaultCenterLng,
  );
  LatLngBounds? _visibleBounds;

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
  final ValueNotifier<IkRedMeCompassSnapshot> _compassSheetNotifier =
      ValueNotifier<IkRedMeCompassSnapshot>(const IkRedMeCompassSnapshot());

  double? get _effectiveHeading => _deviceHeading ?? _gpsHeading;

  void _syncCompassSheetState() {
    final pointTo = _route.pointTo;
    final targetBearing = (_gpsPosition != null && pointTo != null)
        ? normalizeHeadingDegrees(
            _distanceCalc.bearing(_gpsPosition!, pointTo),
          )
        : null;
    final targetDistance = (_gpsPosition != null && pointTo != null)
        ? _distanceCalc.as(LengthUnit.Meter, _gpsPosition!, pointTo)
        : null;

    _compassSheetNotifier.value = IkRedMeCompassSnapshot(
      deviceHeadingDegrees: _effectiveHeading,
      mapRotationDegrees: _mapRotation,
      gpsPosition: _gpsPosition,
      gpsAccuracyMeters: _gpsAccuracyMeters,
      locatingGps: _locatingGps,
      trackingGps: _trackingGps,
      gpsStatusMessage: _gpsStatusMessage,
      targetLabel: _route.pointToLabel.isEmpty ? null : _route.pointToLabel,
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

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final appState = IkRedMeScope.of(context);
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
    _route.setHighlightedNlAlert(alert);
    if (center == null) return;
    final onlinePdok = _isUsingOnlinePdok(IkRedMeScope.read(context));
    final maxZoom = onlinePdok
        ? 19.0
        : (_reader?.header.maxZoom.toDouble() ?? 13.0);
    final targetZoom = math.min(maxZoom, 12.2);
    setState(() {
      _moveMapSafe(center, targetZoom);
    });
  }

  Future<void> _loadPmtiles(IkRedMeAppState appState) async {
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
    unawaited(_gpsSub?.cancel());
    unawaited(_compassSub?.cancel());
    _compassSheetNotifier.dispose();
    unawaited(_reader?.close());
    _route.dispose();
    _mapDownloadService.dispose();
    _searchController.dispose();
    _mapController.dispose();
    super.dispose();
  }

  bool _isUsingOnlinePdok(IkRedMeAppState appState) {
    return !_forceOfflineMap && appState.live.isOnline != false;
  }

  void _focusPlace(IkRedMePlace place) {
    final appState = IkRedMeScope.read(context);
    final onlinePdok = _isUsingOnlinePdok(appState);
    final maxZ = onlinePdok
        ? 19.0
        : (_reader?.header.maxZoom.toDouble() ?? 9.0);
    final targetZoom = math.min(
      maxZ,
      math.max(_currentZoom, onlinePdok ? 14.0 : 8.5),
    );
    final target = LatLng(place.lat, place.lng);

    if (_route.pickTarget != RoutePickTarget.none) {
      _route.applyPickedPoint(target, place.name);
      _searchController.clear();
      _moveMapSafe(target, targetZoom);
      unawaited(_updateEstimate());
      return;
    }

    _route.selectPlace(place);
    _route.clearSearch();
    _searchController.clear();
    _moveMapSafe(target, targetZoom);
    if (place.isEmergencyPoi) {
      _openPoiDetailSheet(place);
    }
  }

  void _openPoiDetailSheet(IkRedMePlace place) {
    unawaited(
      showMapPoiDetailSheet(
        context,
        place: place,
        gpsPosition: _gpsPosition,
        onCalculateDistance: (mode) {
          _route.setTravelMode(mode);
          unawaited(_calculateDistanceToPlace(place));
        },
      ),
    );
  }

  Future<void> _setFromGps() async {
    final pos = await _locateMe(moveCamera: false);
    if (pos == null || !mounted) return;
    _route.setPointFrom(pos, 'Mijn GPS-locatie');
    await _updateEstimate();
  }

  Future<void> _calculateDistanceToPlace(IkRedMePlace place) async {
    _route.prepareRouteToPlace(place);

    if (_route.pointFrom == null) {
      if (_gpsPosition != null) {
        _route.setPointFrom(_gpsPosition!, 'Mijn GPS-locatie');
      } else {
        final gps = await _locateMe(moveCamera: false, quiet: true);
        if (gps != null && mounted) {
          _route.setPointFrom(gps, 'Mijn GPS-locatie');
        } else if (mounted) {
          _route.setPickTarget(RoutePickTarget.from);
          showIkRedMeSnackBar(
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
    final appState = IkRedMeScope.read(context);
    final estimate = await _route.calculateRoute(
      allowOnline: _isUsingOnlinePdok(appState),
    );
    if (!mounted || estimate == null) return;
    _syncCompassSheetState();
    if (_isMapReady) {
      final bounds = LatLngBounds.fromPoints(estimate.points);
      _mapController.fitCamera(
        CameraFit.bounds(
          bounds: bounds,
          padding: const EdgeInsets.fromLTRB(48, 220, 48, 170),
        ),
      );
    }
  }

  void _clearEstimate() {
    _route.clearEstimate();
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
          showIkRedMeSnackBar(context, 'Kaart teruggezet op Noord.');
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
      if (!quiet && mounted) showIkRedMeSnackBar(context, msg);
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
      if (!quiet && mounted) showIkRedMeSnackBar(context, msg);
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
      if (movingHeading != null) _gpsHeading = movingHeading;
    });
    if (mounted) {
      IkRedMeScope.read(
        context,
      ).location.updateLocation(pos.latitude, pos.longitude);
    }
    _syncCompassSheetState();
    if (moveCamera && mounted) {
      final onlinePdok = _isUsingOnlinePdok(IkRedMeScope.read(context));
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
        final onlinePdok = _isUsingOnlinePdok(IkRedMeScope.read(context));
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
          ).listen((update) {
            if (!mounted) return;
            _applyGpsPosition(update, moveCamera: _followGps);
          }, onError: (_) {});

      if (!mounted) return;
      setState(() {
        _trackingGps = true;
        _followGps = true;
        _gpsStatusMessage = null;
      });
      _syncCompassSheetState();
      showIkRedMeSnackBar(
        context,
        'Live GPS actief — je positie en looprichting bewegen mee op de kaart.',
      );
    } catch (_) {
      const msg =
          'Kon GPS-locatie niet bepalen (buiten ontvangst of geen GPS-ontvanger).';
      _gpsStatusMessage = msg;
      _syncCompassSheetState();
      if (mounted) showIkRedMeSnackBar(context, msg);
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
    showIkRedMeSnackBar(context, 'Live GPS-volgen gestopt.');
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
        showIkRedMeSnackBar(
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
      if (!quiet && mounted) showIkRedMeSnackBar(context, msg);
      return null;
    } finally {
      if (mounted) {
        setState(() => _locatingGps = false);
        _syncCompassSheetState();
      }
    }
  }

  void _handleMapTap(LatLng latLng) {
    if (_route.pickTarget != RoutePickTarget.none) {
      final coordLabel =
          '${latLng.latitude.toStringAsFixed(3)}, ${latLng.longitude.toStringAsFixed(3)}';
      _route.applyPickedPoint(latLng, coordLabel);
      unawaited(_updateEstimate());
    } else if (_route.measureMode) {
      _route.addMeasurePoint(latLng);
    } else if (_route.selectedPlace != null) {
      _route.selectPlace(null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final appState = IkRedMeScope.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    if (_loadingMap) {
      return const IkRedMeLoadingView(message: 'Kaart van Nederland openen...');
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

    return ListenableBuilder(
      listenable: _route,
      builder: (context, _) {
        final combinedSearchHits = _route.combinedSearchHits(
          appState.library.places,
        );
        final visibleMarkers = MapMarkerBuilder.buildMarkers(
          emergencyPois: appState.library.emergencyPois,
          enabledPoiKinds: _route.enabledPoiKinds,
          visibleBounds: _visibleBounds,
          currentZoom: _currentZoom,
          selectedPlace: _route.selectedPlace,
          pointFrom: _route.pointFrom,
          pointTo: _route.pointTo,
          gpsPosition: _gpsPosition,
          effectiveHeading: _effectiveHeading,
          measurePoints: _route.measurePoints,
          scheme: scheme,
          onTapPlace: (place) {
            if (_route.pickTarget != RoutePickTarget.none) {
              _focusPlace(place);
            } else {
              _route.selectPlace(place);
              _openPoiDetailSheet(place);
            }
          },
        );
        final nlAlertPolygons = MapMarkerBuilder.buildNlAlertPolygons(
          activeNlAlerts: appState.live.activeNlAlerts,
          highlightedAlert: _route.highlightedNlAlert,
          scheme: scheme,
        );
        final scaleBar = computeMapScaleBar(
          latitude: _currentCenter.latitude,
          zoom: _currentZoom,
        );
        final activeEstimate = _route.activeEstimate;
        final hasRouteCard = activeEstimate != null && !_route.measureMode;
        final hasBottomCard =
            _route.selectedPlace != null || _route.measureMode || hasRouteCard;
        final bottomOverlayOffset = hasRouteCard
            ? 162.0
            : (hasBottomCard ? 128.0 : 20.0);
        final pointTo = _route.pointTo;
        final targetBearing = (_gpsPosition != null && pointTo != null)
            ? normalizeHeadingDegrees(
                _distanceCalc.bearing(_gpsPosition!, pointTo),
              )
            : null;
        final targetDistance = (_gpsPosition != null && pointTo != null)
            ? _distanceCalc.as(LengthUnit.Meter, _gpsPosition!, pointTo)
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
                    if (hasGesture && _followGps) _followGps = false;
                  });
                  _syncCompassSheetState();
                },
                onTap: (_, latLng) => _handleMapTap(latLng),
              ),
              children: [
                TileLayer(
                  urlTemplate: 'pmtiles://{z}/{x}/{y}',
                  tileProvider: _tileProvider!,
                  minZoom: minZoom,
                  maxZoom: _reader!.header.maxZoom.toDouble(),
                  minNativeZoom: _reader!.header.minZoom,
                  maxNativeZoom: _reader!.header.maxZoom,
                ),
                if (onlinePdok)
                  TileLayer(
                    urlTemplate: IkRedMeConstants.pdokBrtTileUrl,
                    userAgentPackageName: IkRedMeConstants.packageName,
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
                if (activeEstimate != null && activeEstimate.points.length >= 2)
                  PolylineLayer(
                    polylines: MapMarkerBuilder.buildRoutePolylines(
                      estimate: activeEstimate,
                      scheme: scheme,
                    ),
                  ),
                if (_route.measurePoints.length >= 2)
                  PolylineLayer(
                    polylines: [
                      Polyline(
                        points: _route.measurePoints,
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
                        pickTarget: _route.pickTarget,
                        onlinePdok: onlinePdok,
                        searchingOnline: _route.searchingOnline,
                        hasQuery: _route.placeQuery.isNotEmpty,
                        onChanged: (v) => _route.onSearchChanged(
                          v,
                          isOffline: appState.live.isOnline == false,
                        ),
                        onClear: () {
                          _searchController.clear();
                          _route.clearSearch();
                        },
                      ),
                      const SizedBox(height: 8),
                      MapFilterBar(
                        locatingGps: _locatingGps,
                        trackingGps: _trackingGps,
                        distancePanelOpen: _route.distancePanelOpen,
                        onlinePdok: onlinePdok,
                        usingDownloadedPmtiles: _usingDownloadedPmtiles,
                        enabledPoiKinds: _route.enabledPoiKinds,
                        measureMode: _route.measureMode,
                        onToggleGps: _toggleOrRecenterGps,
                        onToggleDistancePanel: _route.toggleDistancePanel,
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
                        onTogglePoiKind: _route.togglePoiKind,
                        onToggleMeasureMode: _route.toggleMeasureMode,
                        onOpenLegend: () => showMapLegendModal(context),
                      ),
                      if (_route.highlightedNlAlert != null) ...[
                        const SizedBox(height: 8),
                        MapNlAlertBanner(
                          alert: _route.highlightedNlAlert!,
                          onTap: () => showNlAlertDetailModal(
                            context,
                            alert: _route.highlightedNlAlert!,
                            allAlerts: appState.live.recentNlAlerts,
                            places: appState.library.places,
                          ),
                          onDismiss: () => _route.setHighlightedNlAlert(null),
                        ),
                      ],
                      if (!onlinePdok &&
                          !_usingDownloadedPmtiles &&
                          !_dismissedBasicMapBanner &&
                          !_route.distancePanelOpen &&
                          combinedSearchHits.isEmpty) ...[
                        const SizedBox(height: 8),
                        BasicMapUpgradeBanner(
                          onDownload: () =>
                              showIkRedMeUpdateCenterSheet(context),
                          onDismiss: () =>
                              setState(() => _dismissedBasicMapBanner = true),
                        ),
                      ],
                      if (_route.searchingOnline &&
                          combinedSearchHits.isEmpty) ...[
                        const SizedBox(height: 6),
                        const IkRedMeInlineLoadingBanner(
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
                      if (_route.distancePanelOpen) ...[
                        const SizedBox(height: 8),
                        MapRoutePanel(
                          pickTarget: _route.pickTarget,
                          fromLabel: _route.pointFromLabel,
                          toLabel: _route.pointToLabel,
                          travelMode: _route.travelMode,
                          locatingGps: _locatingGps,
                          calculatingRoute: _route.calculatingRoute,
                          hasClearableSelection: _route.hasClearableSelection,
                          onPickFrom: () {
                            _route.setPickTarget(RoutePickTarget.from);
                            showIkRedMeSnackBar(
                              context,
                              'Zoek startpunt A of tik op de kaart.',
                            );
                          },
                          onPickTo: () {
                            _route.setPickTarget(RoutePickTarget.to);
                            showIkRedMeSnackBar(
                              context,
                              'Zoek bestemming B of tik op de kaart.',
                            );
                          },
                          onUseGpsAsFrom: _setFromGps,
                          onModeChanged: (mode) {
                            _route.setTravelMode(mode);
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
                      cfg?.centerLat ?? IkRedMeConstants.defaultCenterLat,
                      cfg?.centerLng ?? IkRedMeConstants.defaultCenterLng,
                    ),
                    cfg?.defaultZoom ?? IkRedMeConstants.defaultMapZoom,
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

            // Onderste infokaart: Route / Meten / Locatie
            if (hasRouteCard)
              Positioned(
                left: 12,
                right: 12,
                bottom: 14,
                child: DistanceEstimateCard(
                  estimate: activeEstimate,
                  onOpenCompass: _openCompassSheet,
                  onOpenSteps: () => showMapRouteStepsModal(
                    context,
                    estimate: activeEstimate,
                    onOpenCompass: _openCompassSheet,
                  ),
                  onOpenExternalNav: () => launchExternalNavigation(
                    context,
                    lat: activeEstimate.destination.latitude,
                    lng: activeEstimate.destination.longitude,
                    label: activeEstimate.toLabel,
                  ),
                  onClose: _clearEstimate,
                ),
              )
            else if (_route.measureMode)
              Positioned(
                left: 12,
                right: 12,
                bottom: 14,
                child: MeasureDistanceCard(
                  pointCount: _route.measurePoints.length,
                  totalMeters: _route.totalMeasuredMeters,
                  onClear: _route.clearMeasurePoints,
                ),
              )
            else if (_route.selectedPlace != null)
              Positioned(
                left: 12,
                right: 12,
                bottom: 14,
                child: SelectedPlaceCard(
                  place: _route.selectedPlace!,
                  onCalculateDistance: () =>
                      _calculateDistanceToPlace(_route.selectedPlace!),
                  onClose: () => _route.selectPlace(null),
                ),
              ),
          ],
        );
      },
    );
  }
}
