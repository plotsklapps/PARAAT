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
import '../../core/services/osm_routing_service.dart';
import '../../core/storage/paraat_storage.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/paraat_common_widgets.dart';
import 'map_manager_sheet.dart';
import 'widgets/map_legend_sheet.dart';
import 'widgets/map_overlays.dart';
import 'widgets/map_poi_detail_sheet.dart';
import 'widgets/map_route_panel.dart';
import 'widgets/map_saved_routes_sheet.dart';

class OfflineMapPage extends StatefulWidget {
  const OfflineMapPage({super.key});

  @override
  State<OfflineMapPage> createState() => _OfflineMapPageState();
}

class _OfflineMapPageState extends State<OfflineMapPage> {
  final MapController _mapController = MapController();
  final TextEditingController _searchController = TextEditingController();
  final OsmRoutingService _routingService = OsmRoutingService();
  final MapDownloadService _mapDownloadService = MapDownloadService();
  final Distance _distanceCalc = const Distance();

  ParaatStorageSource? _loadedStorage;
  int _loadedMapRevision = -1;
  PmtilesReader? _reader;
  PmtilesTileProvider? _tileProvider;
  bool _usingDownloadedPmtiles = false;
  bool _loadingMap = true;
  String? _mapError;

  // Online OpenStreetMap straatniveau (standaard aan wanneer online) of Offline PMTiles
  bool _forceOfflineMap = false;
  bool _dismissedBasicMapBanner = false;

  double _currentZoom = ParaatConstants.defaultMapZoom;
  LatLng _currentCenter = const LatLng(
    ParaatConstants.defaultCenterLat,
    ParaatConstants.defaultCenterLng,
  );
  LatLngBounds? _visibleBounds;

  // Zoeken (lokaal + live Nominatim NL)
  String _placeQuery = '';
  List<ParaatPlace> _onlineSearchHits = const [];
  Timer? _searchDebounce;
  final Set<EmergencyPoiKind> _enabledPoiKinds = EmergencyPoiKind.values
      .toSet();
  ParaatPlace? _selectedPlace;

  // GPS
  LatLng? _gpsPosition;
  bool _locatingGps = false;

  // A-naar-B Navigatie / Routeplanner
  bool _routePanelOpen = false;
  RouteTravelMode _travelMode = RouteTravelMode.car;
  LatLng? _routeFrom;
  String _routeFromLabel = '';
  LatLng? _routeTo;
  String _routeToLabel = '';
  RoutePickTarget _pickTarget = RoutePickTarget.none;
  bool _calculatingRoute = false;
  ParaatRouteResult? _activeRoute;

  // Afstand meten
  bool _measureMode = false;
  final List<LatLng> _measurePoints = [];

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
    unawaited(_reader?.close());
    _routingService.dispose();
    _mapDownloadService.dispose();
    _searchController.dispose();
    _mapController.dispose();
    super.dispose();
  }

  bool _isUsingOnlineOsm(ParaatAppState appState) {
    return !_forceOfflineMap && appState.isOnline != false;
  }

  void _onSearchChanged(String value, ParaatAppState appState) {
    setState(() => _placeQuery = value);
    _searchDebounce?.cancel();
    if (value.trim().length < 3 || appState.isOnline == false) {
      setState(() => _onlineSearchHits = const []);
      return;
    }
    _searchDebounce = Timer(const Duration(milliseconds: 450), () async {
      final hits = await _routingService.searchNetherlandsOnline(value);
      if (!mounted || _placeQuery.trim() != value.trim()) return;
      setState(() => _onlineSearchHits = hits);
    });
  }

  void _focusPlace(ParaatPlace place) {
    final appState = ParaatScope.of(context);
    final onlineOsm = _isUsingOnlineOsm(appState);
    final maxZ = onlineOsm ? 18.0 : (_reader?.header.maxZoom.toDouble() ?? 9.0);
    final targetZoom = math.min(
      maxZ,
      math.max(_currentZoom, onlineOsm ? 13.0 : 8.5),
    );
    final target = LatLng(place.lat, place.lng);

    if (_pickTarget != RoutePickTarget.none) {
      final isFrom = _pickTarget == RoutePickTarget.from;
      setState(() {
        if (isFrom) {
          _routeFrom = target;
          _routeFromLabel = place.name;
        } else {
          _routeTo = target;
          _routeToLabel = place.name;
        }
        _pickTarget = RoutePickTarget.none;
        _placeQuery = '';
        _onlineSearchHits = const [];
        _searchController.clear();
      });
      _mapController.move(target, targetZoom);
      unawaited(_maybeCalculateRoute());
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
        distanceCalc: _distanceCalc,
        onStartRoute: (mode) {
          setState(() => _travelMode = mode);
          unawaited(_startRouteToPlace(place));
        },
      ),
    );
  }

  Future<void> _setRouteFromGps() async {
    final pos = await _locateMe(moveCamera: false);
    if (pos == null || !mounted) return;
    setState(() {
      _routeFrom = pos;
      _routeFromLabel = 'Mijn GPS-locatie';
      _pickTarget = RoutePickTarget.none;
    });
    await _maybeCalculateRoute();
  }

  Future<void> _startRouteToPlace(ParaatPlace place) async {
    setState(() {
      _routePanelOpen = true;
      _measureMode = false;
      _measurePoints.clear();
      _selectedPlace = null;
      _routeTo = LatLng(place.lat, place.lng);
      _routeToLabel = place.name;
    });

    if (_routeFrom == null) {
      if (_gpsPosition != null) {
        setState(() {
          _routeFrom = _gpsPosition;
          _routeFromLabel = 'Mijn GPS-locatie';
        });
      } else {
        final gps = await _locateMe(moveCamera: false, quiet: true);
        if (gps != null && mounted) {
          setState(() {
            _routeFrom = gps;
            _routeFromLabel = 'Mijn GPS-locatie';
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
    await _maybeCalculateRoute();
  }

  Future<void> _maybeCalculateRoute() async {
    final from = _routeFrom;
    final to = _routeTo;
    if (from == null || to == null) return;

    setState(() => _calculatingRoute = true);
    try {
      final result = await _routingService.calculateRoute(
        from: from,
        to: to,
        mode: _travelMode,
        fromLabel: _routeFromLabel.isEmpty ? 'Startpunt A' : _routeFromLabel,
        toLabel: _routeToLabel.isEmpty ? 'Bestemming B' : _routeToLabel,
      );
      if (!mounted) return;
      setState(() {
        _activeRoute = result;
        _calculatingRoute = false;
      });
      _fitRouteOnMap(result);
    } catch (_) {
      if (!mounted) return;
      setState(() => _calculatingRoute = false);
    }
  }

  void _fitRouteOnMap(ParaatRouteResult route) {
    if (route.points.length < 2) return;
    final bounds = LatLngBounds.fromPoints(route.points);
    _mapController.fitCamera(
      CameraFit.bounds(
        bounds: bounds,
        padding: const EdgeInsets.fromLTRB(48, 220, 48, 170),
      ),
    );
  }

  Future<void> _promptSaveActiveRoute() async {
    final route = _activeRoute;
    if (route == null) return;

    final savedName = await showSaveRouteNameDialog(context, route: route);
    if (savedName == null || savedName.isEmpty || !mounted) return;

    final saved = SavedOfflineRoute(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      name: savedName,
      route: route,
    );
    await ParaatScope.of(context).saveOfflineRoute(saved);
    if (!mounted) return;
    showParaatSnackBar(
      context,
      'Route "$savedName" lokaal opgeslagen (ook offline beschikbaar).',
    );
  }

  void _openSavedRoutesSheet() {
    unawaited(
      showSavedRoutesSheet(
        context,
        onSelectRoute: (route) {
          setState(() {
            _routePanelOpen = true;
            _activeRoute = route;
            _travelMode = route.mode;
            _routeFrom = route.points.isNotEmpty ? route.points.first : null;
            _routeTo = route.points.isNotEmpty ? route.points.last : null;
            _routeFromLabel = route.fromLabel;
            _routeToLabel = route.toLabel;
          });
          _fitRouteOnMap(route);
        },
      ),
    );
  }

  Future<LatLng?> _locateMe({
    bool moveCamera = true,
    bool quiet = false,
  }) async {
    setState(() => _locatingGps = true);
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        if (!quiet && mounted) {
          showParaatSnackBar(
            context,
            'GPS/Locatieservices staan uit op dit apparaat.',
          );
        }
        return null;
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        if (!quiet && mounted) {
          showParaatSnackBar(
            context,
            'Locatietoestemming geweigerd. De kaart werkt ook zonder GPS.',
          );
        }
        return null;
      }

      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 12),
        ),
      );
      if (!mounted) return null;
      final point = LatLng(pos.latitude, pos.longitude);
      setState(() => _gpsPosition = point);
      if (moveCamera) {
        final onlineOsm = _isUsingOnlineOsm(ParaatScope.of(context));
        final maxZ = onlineOsm
            ? 18.0
            : (_reader?.header.maxZoom.toDouble() ?? 9.0);
        _mapController.move(point, math.min(maxZ, onlineOsm ? 14.0 : 8.5));
      }
      if (!quiet) {
        showParaatSnackBar(
          context,
          'GPS-positie gevonden (${pos.latitude.toStringAsFixed(4)}, ${pos.longitude.toStringAsFixed(4)})',
        );
      }
      return point;
    } catch (_) {
      if (!quiet && mounted) {
        showParaatSnackBar(
          context,
          'Kon GPS-locatie niet bepalen (buiten ontvangst of geen GPS-ontvanger).',
        );
      }
      return null;
    } finally {
      if (mounted) setState(() => _locatingGps = false);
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

  ({double widthPx, String label}) _computeScaleBar() {
    final metersPerPixel =
        156543.03392 *
        math.cos(_currentCenter.latitude * math.pi / 180.0) /
        math.pow(2.0, _currentZoom);
    const candidatesMeters = <double>[
      100,
      200,
      500,
      1000,
      2000,
      5000,
      10000,
      20000,
      50000,
      100000,
    ];
    for (final m in candidatesMeters) {
      final px = m / metersPerPixel;
      if (px >= 56 && px <= 135) {
        final label = m >= 1000 ? '${(m / 1000).round()} km' : '${m.round()} m';
        return (widthPx: px, label: label);
      }
    }
    return (widthPx: 90, label: formatDistanceMeters(90 * metersPerPixel));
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

    // `emergencyPois` is al vooraf gesorteerd op `mapPriority` in ParaatAppState,
    // dus we kunnen direct stoppen zodra `maxMarkersOnScreen` bereikt is.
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
                  color: place.kindColor,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2),
                  boxShadow: const [
                    BoxShadow(
                      color: Colors.black45,
                      blurRadius: 4,
                      offset: Offset(0, 2),
                    ),
                  ],
                ),
                child: Icon(
                  place.kindIcon,
                  size: _selectedPlace == place
                      ? 22
                      : (_currentZoom >= 11 ? 18 : 14),
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ),
      if (_routeFrom != null)
        _buildRoutePinMarker(_routeFrom!, 'A', const Color(0xFF1B5E20)),
      if (_routeTo != null)
        _buildRoutePinMarker(_routeTo!, 'B', const Color(0xFF0D47A1)),
      if (_gpsPosition != null)
        Marker(
          point: _gpsPosition!,
          width: 32,
          height: 32,
          child: Container(
            decoration: BoxDecoration(
              color: Colors.cyanAccent.withValues(alpha: 0.28),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.cyanAccent, width: 2.5),
            ),
            child: const Center(
              child: Icon(
                Icons.my_location_rounded,
                size: 16,
                color: Colors.white,
              ),
            ),
          ),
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
              border: Border.all(color: Colors.white, width: 2),
            ),
            child: Center(
              child: Text(
                '${i + 1}',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ),
    ];
  }

  Marker _buildRoutePinMarker(LatLng point, String letter, Color color) {
    return Marker(
      point: point,
      width: 36,
      height: 36,
      child: Container(
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 2.5),
          boxShadow: const [
            BoxShadow(
              color: Colors.black54,
              blurRadius: 4,
              offset: Offset(0, 2),
            ),
          ],
        ),
        child: Center(
          child: Text(
            letter,
            style: const TextStyle(
              color: Colors.white,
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
          _routeFrom = latLng;
          _routeFromLabel = coordLabel;
        } else {
          _routeTo = latLng;
          _routeToLabel = coordLabel;
        }
        _pickTarget = RoutePickTarget.none;
      });
      unawaited(_maybeCalculateRoute());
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
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 12),
            Text('Kaart van Nederland openen...'),
          ],
        ),
      );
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

    final onlineOsm = _isUsingOnlineOsm(appState);
    final minZoom = _reader!.header.minZoom.toDouble();
    final maxZoom = onlineOsm ? 18.0 : _reader!.header.maxZoom.toDouble();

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
    final scaleBar = _computeScaleBar();
    final hasBottomCard =
        _selectedPlace != null || _measureMode || _activeRoute != null;

    return Stack(
      children: [
        FlutterMap(
          mapController: _mapController,
          options: MapOptions(
            initialCenter: _currentCenter,
            initialZoom: _currentZoom,
            minZoom: minZoom,
            maxZoom: maxZoom,
            backgroundColor: const Color(0xFF14263A),
            onPositionChanged: (camera, _) {
              setState(() {
                _currentZoom = camera.zoom;
                _currentCenter = camera.center;
                _visibleBounds = camera.visibleBounds;
              });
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
            if (onlineOsm)
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'nl.paraat.paraat',
                minZoom: minZoom,
                maxZoom: 18,
              ),
            if (_activeRoute != null && _activeRoute!.points.length >= 2)
              PolylineLayer(
                polylines: [
                  Polyline(
                    points: _activeRoute!.points,
                    color: _activeRoute!.isOfflineDirectEstimate
                        ? const Color(0xFF4E1B00)
                        : const Color(0xFF0A1D42),
                    strokeWidth: 10,
                  ),
                  Polyline(
                    points: _activeRoute!.points,
                    color: _activeRoute!.isOfflineDirectEstimate
                        ? const Color(0xFFD84315)
                        : const Color(0xFF1565C0),
                    strokeWidth: 6,
                  ),
                ],
              ),
            if (_measurePoints.length >= 2)
              PolylineLayer(
                polylines: [
                  Polyline(
                    points: _measurePoints,
                    color: Colors.cyanAccent,
                    strokeWidth: 4,
                  ),
                ],
              ),
            MarkerLayer(markers: visibleMarkers),
          ],
        ),

        // Bovenste zoekbalk, chips & A→B routeplanner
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
                                  : (onlineOsm
                                        ? 'Zoek adres, stad of ziekenhuis in Nederland...'
                                        : 'Zoek stad of ziekenhuis (offline)...')),
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffixIcon: _placeQuery.isNotEmpty
                            ? IconButton(
                                onPressed: () {
                                  _searchController.clear();
                                  setState(() {
                                    _placeQuery = '';
                                    _onlineSearchHits = const [];
                                  });
                                },
                                icon: const Icon(Icons.close_rounded),
                              )
                            : null,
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
                  _buildFilterChipBar(appState, onlineOsm),
                  if (!onlineOsm &&
                      !_usingDownloadedPmtiles &&
                      !_dismissedBasicMapBanner &&
                      !_routePanelOpen &&
                      combinedSearchHits.isEmpty) ...[
                    const SizedBox(height: 8),
                    BasicMapUpgradeBanner(
                      onDownload: () => showMapManagerSheet(context),
                      onDismiss: () =>
                          setState(() => _dismissedBasicMapBanner = true),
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
                              color: place.kindColor,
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
                  if (_routePanelOpen) ...[
                    const SizedBox(height: 8),
                    MapRoutePanel(
                      pickTarget: _pickTarget,
                      fromLabel: _routeFromLabel,
                      toLabel: _routeToLabel,
                      travelMode: _travelMode,
                      locatingGps: _locatingGps,
                      calculatingRoute: _calculatingRoute,
                      hasClearableRoute:
                          _activeRoute != null ||
                          _routeFrom != null ||
                          _routeTo != null,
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
                      onUseGpsAsFrom: _setRouteFromGps,
                      onModeChanged: (mode) {
                        setState(() => _travelMode = mode);
                        unawaited(_maybeCalculateRoute());
                      },
                      onClearRoute: () {
                        setState(() {
                          _routeFrom = null;
                          _routeTo = null;
                          _routeFromLabel = '';
                          _routeToLabel = '';
                          _activeRoute = null;
                          _pickTarget = RoutePickTarget.none;
                        });
                      },
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),

        // Rechter kaartbediening (GPS, zoom, reset)
        Positioned(
          right: 12,
          bottom: hasBottomCard ? 132 : 24,
          child: MapControlsOverlay(
            locatingGps: _locatingGps,
            onLocateGps: _locateMe,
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

        // Schaalbalk & OSM-bronvermelding linksonder
        Positioned(
          left: 12,
          bottom: hasBottomCard ? 132 : 20,
          child: MapScaleBar(
            label: scaleBar.label,
            widthPx: scaleBar.widthPx,
            zoom: _currentZoom,
          ),
        ),

        // Onderste infokaart: Actieve A→B Route / Meten / Geselecteerde plaats
        if (_activeRoute != null && !_measureMode)
          Positioned(
            left: 12,
            right: 12,
            bottom: 14,
            child: ActiveRouteBottomCard(
              route: _activeRoute!,
              onSave: _promptSaveActiveRoute,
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
              onRoute: () => _startRouteToPlace(_selectedPlace!),
              onClose: () => setState(() => _selectedPlace = null),
            ),
          ),
      ],
    );
  }

  Widget _buildFilterChipBar(ParaatAppState appState, bool onlineOsm) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          FilterChip(
            avatar: const Icon(Icons.directions_rounded, size: 16),
            label: const Text('Route A→B'),
            selected: _routePanelOpen,
            onSelected: (v) {
              setState(() {
                _routePanelOpen = v;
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
          ActionChip(
            avatar: const Icon(Icons.bookmark_rounded, size: 16),
            label: Text('Routes (${appState.savedRoutes.length})'),
            onPressed: _openSavedRoutesSheet,
          ),
          const SizedBox(width: 6),
          FilterChip(
            avatar: Icon(
              onlineOsm ? Icons.public_rounded : Icons.offline_pin_rounded,
              size: 16,
            ),
            label: Text(
              onlineOsm
                  ? 'OSM Online'
                  : (_usingDownloadedPmtiles ? 'Offline NL' : 'Offline basis'),
            ),
            selected: !onlineOsm,
            onSelected: (_) {
              setState(() {
                _forceOfflineMap = !_forceOfflineMap;
                if (!_isUsingOnlineOsm(appState) &&
                    _currentZoom > _reader!.header.maxZoom) {
                  _mapController.move(
                    _currentCenter,
                    _reader!.header.maxZoom.toDouble(),
                  );
                }
              });
            },
          ),
          const SizedBox(width: 6),
          ActionChip(
            avatar: const Icon(Icons.download_for_offline_rounded, size: 16),
            label: const Text('Kaartupdate'),
            onPressed: () => showMapManagerSheet(context),
          ),
          for (final kind in EmergencyPoiKind.values) ...[
            const SizedBox(width: 6),
            FilterChip(
              avatar: Icon(kind.icon, size: 16, color: kind.color),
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
                  _routePanelOpen = false;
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
