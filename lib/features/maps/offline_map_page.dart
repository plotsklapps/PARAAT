import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/app_state.dart';
import '../../core/maps/map_download_service.dart';
import '../../core/maps/pmtiles_reader.dart';
import '../../core/maps/pmtiles_tile_provider.dart';
import '../../core/models/paraat_models.dart';
import '../../core/models/routing_models.dart';
import '../../core/services/osm_routing_service.dart';
import '../../core/storage/paraat_storage.dart';
import 'map_manager_sheet.dart';

enum _RoutePickTarget { none, from, to }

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

  double _currentZoom = 7.2;
  LatLng _currentCenter = const LatLng(52.13, 5.29);
  LatLngBounds? _visibleBounds;

  // Zoeken (lokaal + live Nominatim NL)
  String _placeQuery = '';
  List<ParaatPlace> _onlineSearchHits = const [];
  Timer? _searchDebounce;
  final Set<String> _enabledPoiKinds = <String>{
    'ziekenhuis',
    'huisartsenpost',
    'politie',
    'brandweer',
    'aed',
    'apotheek',
    'drinkwater',
    'gemeentehuis',
  };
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
  _RoutePickTarget _pickTarget = _RoutePickTarget.none;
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
      _loadPmtiles(appState);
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
            .clamp(reader.header.minZoom.toDouble(),
                reader.header.maxZoom.toDouble());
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
    _reader?.close();
    _routingService.dispose();
    _mapDownloadService.dispose();
    _searchController.dispose();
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
    final maxZ =
        onlineOsm ? 18.0 : (_reader?.header.maxZoom.toDouble() ?? 9.0);
    final targetZoom =
        math.min(maxZ, math.max(_currentZoom, onlineOsm ? 13.0 : 8.5));
    final target = LatLng(place.lat, place.lng);

    if (_pickTarget == _RoutePickTarget.from) {
      setState(() {
        _routeFrom = target;
        _routeFromLabel = place.name;
        _pickTarget = _RoutePickTarget.none;
        _placeQuery = '';
        _onlineSearchHits = const [];
        _searchController.clear();
      });
      _mapController.move(target, targetZoom);
      _maybeCalculateRoute();
      return;
    }

    if (_pickTarget == _RoutePickTarget.to) {
      setState(() {
        _routeTo = target;
        _routeToLabel = place.name;
        _pickTarget = _RoutePickTarget.none;
        _placeQuery = '';
        _onlineSearchHits = const [];
        _searchController.clear();
      });
      _mapController.move(target, targetZoom);
      _maybeCalculateRoute();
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
      _showPoiDetailSheet(place);
    }
  }

  void _showPoiDetailSheet(ParaatPlace place) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetCtx) {
        final theme = Theme.of(sheetCtx);
        final scheme = theme.colorScheme;
        final gpsDist = _gpsPosition != null
            ? _formatDistance(
                _distanceCalc.as(
                  LengthUnit.Meter,
                  _gpsPosition!,
                  LatLng(place.lat, place.lng),
                ),
              )
            : null;

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: place.kindColor.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: place.kindColor.withValues(alpha: 0.55),
                        ),
                      ),
                      child: Icon(
                        place.kindIcon,
                        color: place.kindColor,
                        size: 28,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: place.kindColor,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              place.kindLabel.toUpperCase(),
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.4,
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            place.name,
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Card(
                  color: scheme.surfaceContainerHigh,
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(Icons.location_on_rounded,
                                size: 20, color: scheme.primary),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    place.address != null &&
                                            place.address!.isNotEmpty
                                        ? place.address!
                                        : '${place.region}, Nederland',
                                    style: theme.textTheme.bodyLarge?.copyWith(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Coördinaten: ${place.lat.toStringAsFixed(5)}, ${place.lng.toStringAsFixed(5)}'
                                    '${gpsDist != null ? ' • $gpsDist hemelsbreed' : ''}',
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        if (place.notes != null && place.notes!.isNotEmpty) ...[
                          const Divider(height: 18),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(Icons.info_outline_rounded,
                                  size: 20, color: scheme.primary),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  place.notes!,
                                  style: theme.textTheme.bodyMedium,
                                ),
                              ),
                            ],
                          ),
                        ],
                        if (place.phone != null && place.phone!.isNotEmpty) ...[
                          const Divider(height: 20),
                          Row(
                            children: [
                              Icon(Icons.phone_rounded,
                                  size: 20, color: scheme.primary),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  place.phone!,
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              OutlinedButton.icon(
                                onPressed: () async {
                                  final cleaned = place.phone!
                                      .replaceAll(RegExp(r'[^0-9+]'), '');
                                  final uri = Uri(scheme: 'tel', path: cleaned);
                                  await launchUrl(uri);
                                },
                                icon: const Icon(Icons.call_rounded, size: 16),
                                label: const Text('Bel'),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                if (place.kind == 'aed') ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: scheme.errorContainer.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: scheme.error.withValues(alpha: 0.5),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.emergency_rounded,
                            size: 18, color: scheme.error),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Bel bij een hartstilstand altijd direct 112. Bij een afgesloten AED-kast geeft de meldkamer de pincode.',
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                Text(
                  'Wil je navigatie starten naar deze locatie?',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    for (var i = 0; i < RouteTravelMode.values.length; i++) ...[
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: () {
                            final mode = RouteTravelMode.values[i];
                            Navigator.of(sheetCtx).pop();
                            setState(() => _travelMode = mode);
                            _startRouteToPlace(place);
                          },
                          icon: Icon(RouteTravelMode.values[i].icon, size: 18),
                          label: Text(RouteTravelMode.values[i].label),
                        ),
                      ),
                      if (i < RouteTravelMode.values.length - 1)
                        const SizedBox(width: 8),
                    ],
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _setRouteFromGps() async {
    final pos = await _locateMe(moveCamera: false);
    if (pos == null || !mounted) return;
    setState(() {
      _routeFrom = pos;
      _routeFromLabel = 'Mijn GPS-locatie';
      _pickTarget = _RoutePickTarget.none;
    });
    _maybeCalculateRoute();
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
        // Probeer stilletjes GPS; zo niet, vraag gebruiker een startpunt te kiezen.
        final gps = await _locateMe(moveCamera: false, quiet: true);
        if (gps != null && mounted) {
          setState(() {
            _routeFrom = gps;
            _routeFromLabel = 'Mijn GPS-locatie';
          });
        } else if (mounted) {
          setState(() => _pickTarget = _RoutePickTarget.from);
          _showSnack('Kies startpunt (A) via de zoekbalk of tik op de kaart.');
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

    final nameCtrl = TextEditingController(
      text: '${route.fromLabel} → ${route.toLabel}',
    );
    final savedName = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Noodroute opslaan voor offline'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${route.mode.label} • ${route.distanceLabel} • ${route.durationLabel}',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: nameCtrl,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'Naam van deze route',
                hintText: 'Bijv. Thuis → Verzamelpunt',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Annuleren'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(nameCtrl.text.trim()),
            child: const Text('Opslaan'),
          ),
        ],
      ),
    );
    nameCtrl.dispose();

    if (savedName == null || savedName.isEmpty || !mounted) return;
    final saved = SavedOfflineRoute(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      name: savedName,
      route: route,
    );
    await ParaatScope.of(context).saveOfflineRoute(saved);
    _showSnack('Route "$savedName" lokaal opgeslagen (ook offline beschikbaar).');
  }

  void _showSavedRoutesSheet() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) {
        final appState = ParaatScope.of(context);
        final routes = appState.savedRoutes;
        final theme = Theme.of(context);
        final scheme = theme.colorScheme;

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Opgeslagen offline noodroutes (${routes.length})',
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                if (routes.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: Text(
                      'Je hebt nog geen routes opgeslagen. Bereken eerst een A→B route '
                      '(Auto, Fiets of Lopen) en tik op “Opslaan voor offline” zodat je '
                      'route zonder internet altijd klaarstaat.',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  )
                else
                  Flexible(
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: routes.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final item = routes[index];
                        final r = item.route;
                        return Card(
                          child: ListTile(
                            leading: Icon(r.mode.icon, color: scheme.primary),
                            title: Text(
                              item.name,
                              style:
                                  const TextStyle(fontWeight: FontWeight.w700),
                            ),
                            subtitle: Text(
                              '${r.mode.label} • ${r.distanceLabel} • ${r.durationLabel}'
                              '${r.isOfflineDirectEstimate ? ' (hemelsbreed)' : ' (OSM-wegen)'}',
                            ),
                            trailing: IconButton(
                              tooltip: 'Verwijderen',
                              onPressed: () {
                                appState.deleteOfflineRoute(item.id);
                                Navigator.of(context).pop();
                              },
                              icon: const Icon(Icons.delete_outline_rounded),
                            ),
                            onTap: () {
                              Navigator.of(context).pop();
                              setState(() {
                                _routePanelOpen = true;
                                _activeRoute = r;
                                _travelMode = r.mode;
                                _routeFrom =
                                    r.points.isNotEmpty ? r.points.first : null;
                                _routeTo =
                                    r.points.isNotEmpty ? r.points.last : null;
                                _routeFromLabel = r.fromLabel;
                                _routeToLabel = r.toLabel;
                              });
                              _fitRouteOnMap(r);
                            },
                          ),
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<LatLng?> _locateMe({bool moveCamera = true, bool quiet = false}) async {
    setState(() => _locatingGps = true);
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        if (!quiet) {
          _showSnack('GPS/Locatieservices staan uit op dit apparaat.');
        }
        return null;
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        if (!quiet) {
          _showSnack(
              'Locatietoestemming geweigerd. De kaart werkt ook zonder GPS.');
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
        final maxZ =
            onlineOsm ? 18.0 : (_reader?.header.maxZoom.toDouble() ?? 9.0);
        _mapController.move(point, math.min(maxZ, onlineOsm ? 14.0 : 8.5));
      }
      if (!quiet) {
        _showSnack(
          'GPS-positie gevonden (${pos.latitude.toStringAsFixed(4)}, ${pos.longitude.toStringAsFixed(4)})',
        );
      }
      return point;
    } catch (_) {
      if (!quiet) {
        _showSnack(
            'Kon GPS-locatie niet bepalen (buiten ontvangst of geen GPS-ontvanger).');
      }
      return null;
    } finally {
      if (mounted) setState(() => _locatingGps = false);
    }
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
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

  String _formatDistance(double meters) {
    if (meters >= 1000) {
      return '${(meters / 1000).toStringAsFixed(1)} km';
    }
    return '${meters.round()} m';
  }

  ({double widthPx, String label}) _computeScaleBar() {
    final metersPerPixel = 156543.03392 *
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
    return (widthPx: 90, label: _formatDistance(90 * metersPerPixel));
  }

  void _showLegendSheet() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) {
        final theme = Theme.of(context);
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Kaartlegenda (Nederland)',
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 14),
                const _LegendRow(
                  color: Color(0xFFD32F2F),
                  label: 'Ziekenhuizen & Spoedeisende Hulp',
                ),
                const _LegendRow(
                  color: Color(0xFFC2185B),
                  label: 'Huisartsenposten (HAP / Spoedpost)',
                ),
                const _LegendRow(
                  color: Color(0xFF1565C0),
                  label: 'Politiebureaus',
                ),
                const _LegendRow(
                  color: Color(0xFFE65100),
                  label: 'Brandweerkazernes',
                ),
                const _LegendRow(
                  color: Color(0xFF00897B),
                  label: 'Openbare AED’s (zichtbaar bij inzoomen)',
                ),
                const _LegendRow(
                  color: Color(0xFF2E7D32),
                  label: 'Apotheken (zichtbaar bij inzoomen)',
                ),
                const _LegendRow(
                  color: Color(0xFF0288D1),
                  label: 'Openbare drinkwatertappunten (zichtbaar bij inzoomen)',
                ),
                const _LegendRow(
                  color: Color(0xFF6D4C41),
                  label: 'Gemeentehuizen (nood-/informatiepunt)',
                ),
                const _LegendRow(
                  color: Color(0xFF1565C0),
                  label: 'Berekende of opgeslagen A→B route',
                ),
                const SizedBox(height: 12),
                Text(
                  'Online gebruikt PARAAT OpenStreetMap tot straatniveau (© OpenStreetMap-bijdragers). '
                  'Zonder internet schakelt de app automatisch over naar de lokale offline kaart van Nederland.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final appState = ParaatScope.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final places = appState.places;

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
        : places
            .where((p) {
              return p.name.toLowerCase().contains(queryLower) ||
                  p.region.toLowerCase().contains(queryLower) ||
                  p.kindLabel.toLowerCase().contains(queryLower) ||
                  (p.address?.toLowerCase().contains(queryLower) ?? false);
            })
            .take(6)
            .toList();
    final combinedSearchHits = <ParaatPlace>[
      ...localMatches,
      ..._onlineSearchHits.where(
        (online) => !localMatches
            .any((l) => l.name.toLowerCase() == online.name.toLowerCase()),
      ),
    ].take(8).toList();

    // Slimme viewport-culling voor alle 10.959 Nederlandse noodlocaties (altijd 60 fps!)
    final bounds = _visibleBounds;
    final singleCategoryFocused = _enabledPoiKinds.length == 1;
    final maxMarkersOnScreen =
        _currentZoom >= 12.0 ? 350 : (_currentZoom >= 9.5 ? 200 : 120);
    final inViewPois = <ParaatPlace>[];
    for (final place in places) {
      if (!place.isEmergencyPoi) continue;
      if (!_enabledPoiKinds.contains(place.kind)) continue;

      if (!singleCategoryFocused) {
        // Uitgezoomd op heel NL: eerst ziekenhuizen & huisartsenposten
        if (_currentZoom < 9.0 &&
            place.kind != 'ziekenhuis' &&
            place.kind != 'huisartsenpost') {
          continue;
        }
        // Op provincie/regioniveau: ook politie, brandweer & gemeentehuizen
        if (_currentZoom < 11.5 &&
            (place.kind == 'aed' ||
                place.kind == 'apotheek' ||
                place.kind == 'drinkwater')) {
          continue;
        }
      }

      if (bounds != null && !bounds.contains(LatLng(place.lat, place.lng))) {
        continue;
      }
      inViewPois.add(place);
    }
    inViewPois.sort((a, b) => a.mapPriority.compareTo(b.mapPriority));
    final displayedPois = inViewPois.take(maxMarkersOnScreen).toList();

    final visibleMarkers = <Marker>[
      for (final place in displayedPois)
        Marker(
          point: LatLng(place.lat, place.lng),
          width: _selectedPlace == place ? 42 : (_currentZoom >= 11 ? 34 : 28),
          height: _selectedPlace == place ? 42 : (_currentZoom >= 11 ? 34 : 28),
          child: GestureDetector(
            onTap: () {
              if (_pickTarget != _RoutePickTarget.none) {
                _focusPlace(place);
              } else {
                setState(() => _selectedPlace = place);
                _showPoiDetailSheet(place);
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
        Marker(
          point: _routeFrom!,
          width: 36,
          height: 36,
          child: Container(
            decoration: BoxDecoration(
              color: const Color(0xFF1B5E20),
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
            child: const Center(
              child: Text(
                'A',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ),
        ),
      if (_routeTo != null)
        Marker(
          point: _routeTo!,
          width: 36,
          height: 36,
          child: Container(
            decoration: BoxDecoration(
              color: const Color(0xFF0D47A1),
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
            child: const Center(
              child: Text(
                'B',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ),
        ),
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
              child:
                  Icon(Icons.my_location_rounded, size: 16, color: Colors.white),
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
            onTap: (_, latLng) {
              if (_pickTarget == _RoutePickTarget.from) {
                setState(() {
                  _routeFrom = latLng;
                  _routeFromLabel =
                      '${latLng.latitude.toStringAsFixed(3)}, ${latLng.longitude.toStringAsFixed(3)}';
                  _pickTarget = _RoutePickTarget.none;
                });
                _maybeCalculateRoute();
              } else if (_pickTarget == _RoutePickTarget.to) {
                setState(() {
                  _routeTo = latLng;
                  _routeToLabel =
                      '${latLng.latitude.toStringAsFixed(3)}, ${latLng.longitude.toStringAsFixed(3)}';
                  _pickTarget = _RoutePickTarget.none;
                });
                _maybeCalculateRoute();
              } else if (_measureMode) {
                setState(() => _measurePoints.add(latLng));
              } else if (_selectedPlace != null) {
                setState(() => _selectedPlace = null);
              }
            },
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
            // Wanneer online (en niet geforceerd offline): OpenStreetMap straatniveau erbovenop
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
                  // Donkere buitenrand (casing) voor maximaal contrast op lichte én donkere kaarten
                  Polyline(
                    points: _activeRoute!.points,
                    color: _activeRoute!.isOfflineDirectEstimate
                        ? const Color(0xFF4E1B00)
                        : const Color(0xFF0A1D42),
                    strokeWidth: 10,
                    strokeCap: StrokeCap.round,
                    strokeJoin: StrokeJoin.round,
                  ),
                  // Diepe kernlijn
                  Polyline(
                    points: _activeRoute!.points,
                    color: _activeRoute!.isOfflineDirectEstimate
                        ? const Color(0xFFD84315)
                        : const Color(0xFF1565C0),
                    strokeWidth: 6,
                    strokeCap: StrokeCap.round,
                    strokeJoin: StrokeJoin.round,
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
                        hintText: _pickTarget == _RoutePickTarget.from
                            ? 'Zoek startpunt A (of tik op de kaart)...'
                            : (_pickTarget == _RoutePickTarget.to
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
                  SingleChildScrollView(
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
                                _pickTarget = _RoutePickTarget.none;
                              }
                            });
                          },
                        ),
                        const SizedBox(width: 6),
                        ActionChip(
                          avatar: const Icon(Icons.bookmark_rounded, size: 16),
                          label: Text('Routes (${appState.savedRoutes.length})'),
                          onPressed: _showSavedRoutesSheet,
                        ),
                        const SizedBox(width: 6),
                        FilterChip(
                          avatar: Icon(
                            onlineOsm
                                ? Icons.public_rounded
                                : Icons.offline_pin_rounded,
                            size: 16,
                          ),
                          label: Text(
                            onlineOsm
                                ? 'OSM Online'
                                : (_usingDownloadedPmtiles
                                    ? 'Offline NL'
                                    : 'Offline basis'),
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
                          avatar: const Icon(
                              Icons.download_for_offline_rounded,
                              size: 16),
                          label: const Text('Kaartupdate'),
                          onPressed: () => showMapManagerSheet(context),
                        ),
                        const SizedBox(width: 6),
                        FilterChip(
                          avatar: const Icon(
                            Icons.local_hospital_rounded,
                            size: 16,
                            color: Color(0xFFD32F2F),
                          ),
                          label: const Text('Ziekenhuizen'),
                          selected: _enabledPoiKinds.contains('ziekenhuis'),
                          onSelected: (v) => setState(() {
                            if (v) {
                              _enabledPoiKinds.add('ziekenhuis');
                            } else {
                              _enabledPoiKinds.remove('ziekenhuis');
                            }
                          }),
                        ),
                        const SizedBox(width: 6),
                        FilterChip(
                          avatar: const Icon(
                            Icons.medical_services_rounded,
                            size: 16,
                            color: Color(0xFFC2185B),
                          ),
                          label: const Text('Huisartsenpost'),
                          selected: _enabledPoiKinds.contains('huisartsenpost'),
                          onSelected: (v) => setState(() {
                            if (v) {
                              _enabledPoiKinds.add('huisartsenpost');
                            } else {
                              _enabledPoiKinds.remove('huisartsenpost');
                            }
                          }),
                        ),
                        const SizedBox(width: 6),
                        FilterChip(
                          avatar: const Icon(
                            Icons.local_police_rounded,
                            size: 16,
                            color: Color(0xFF1565C0),
                          ),
                          label: const Text('Politie'),
                          selected: _enabledPoiKinds.contains('politie'),
                          onSelected: (v) => setState(() {
                            if (v) {
                              _enabledPoiKinds.add('politie');
                            } else {
                              _enabledPoiKinds.remove('politie');
                            }
                          }),
                        ),
                        const SizedBox(width: 6),
                        FilterChip(
                          avatar: const Icon(
                            Icons.local_fire_department_rounded,
                            size: 16,
                            color: Color(0xFFE65100),
                          ),
                          label: const Text('Brandweer'),
                          selected: _enabledPoiKinds.contains('brandweer'),
                          onSelected: (v) => setState(() {
                            if (v) {
                              _enabledPoiKinds.add('brandweer');
                            } else {
                              _enabledPoiKinds.remove('brandweer');
                            }
                          }),
                        ),
                        const SizedBox(width: 6),
                        FilterChip(
                          avatar: const Icon(
                            Icons.monitor_heart_rounded,
                            size: 16,
                            color: Color(0xFF00897B),
                          ),
                          label: const Text('AED'),
                          selected: _enabledPoiKinds.contains('aed'),
                          onSelected: (v) => setState(() {
                            if (v) {
                              _enabledPoiKinds.add('aed');
                            } else {
                              _enabledPoiKinds.remove('aed');
                            }
                          }),
                        ),
                        const SizedBox(width: 6),
                        FilterChip(
                          avatar: const Icon(
                            Icons.local_pharmacy_rounded,
                            size: 16,
                            color: Color(0xFF2E7D32),
                          ),
                          label: const Text('Apotheken'),
                          selected: _enabledPoiKinds.contains('apotheek'),
                          onSelected: (v) => setState(() {
                            if (v) {
                              _enabledPoiKinds.add('apotheek');
                            } else {
                              _enabledPoiKinds.remove('apotheek');
                            }
                          }),
                        ),
                        const SizedBox(width: 6),
                        FilterChip(
                          avatar: const Icon(
                            Icons.water_drop_rounded,
                            size: 16,
                            color: Color(0xFF0288D1),
                          ),
                          label: const Text('Drinkwater'),
                          selected: _enabledPoiKinds.contains('drinkwater'),
                          onSelected: (v) => setState(() {
                            if (v) {
                              _enabledPoiKinds.add('drinkwater');
                            } else {
                              _enabledPoiKinds.remove('drinkwater');
                            }
                          }),
                        ),
                        const SizedBox(width: 6),
                        FilterChip(
                          avatar: const Icon(
                            Icons.account_balance_rounded,
                            size: 16,
                            color: Color(0xFF6D4C41),
                          ),
                          label: const Text('Gemeentehuis'),
                          selected: _enabledPoiKinds.contains('gemeentehuis'),
                          onSelected: (v) => setState(() {
                            if (v) {
                              _enabledPoiKinds.add('gemeentehuis');
                            } else {
                              _enabledPoiKinds.remove('gemeentehuis');
                            }
                          }),
                        ),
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
                                _pickTarget = _RoutePickTarget.none;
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
                          onPressed: _showLegendSheet,
                        ),
                      ],
                    ),
                  ),

                  // Duidelijke melding alleen wanneer gebruiker op de compacte basiskaart zit
                  // en de volledige OpenStreetMap-kaart van Nederland nog NIET heeft gedownload.
                  if (!onlineOsm &&
                      !_usingDownloadedPmtiles &&
                      !_dismissedBasicMapBanner &&
                      !_routePanelOpen &&
                      combinedSearchHits.isEmpty) ...[
                    const SizedBox(height: 8),
                    Card(
                      elevation: 4,
                      color: scheme.surfaceContainerHigh,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: BorderSide(
                          color: scheme.primary.withValues(alpha: 0.55),
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
                        child: Row(
                          children: [
                            Icon(
                              Icons.download_for_offline_rounded,
                              color: scheme.primary,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'Compacte basiskaart actief. Download de volledige OpenStreetMap-kaart van Nederland voor straatdetail.',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            FilledButton(
                              onPressed: () => showMapManagerSheet(context),
                              style: FilledButton.styleFrom(
                                minimumSize: const Size(0, 36),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                                textStyle: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              child: const Text('Download'),
                            ),
                            IconButton(
                              tooltip: 'Sluiten',
                              visualDensity: VisualDensity.compact,
                              onPressed: () => setState(
                                () => _dismissedBasicMapBanner = true,
                              ),
                              icon: const Icon(Icons.close_rounded, size: 18),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],

                  // Zoekresultaten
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
                              style:
                                  const TextStyle(fontWeight: FontWeight.w600),
                            ),
                            subtitle: Text(place.subtitle),
                            onTap: () => _focusPlace(place),
                          );
                        },
                      ),
                    ),
                  ],

                  // A → B Routeplanner paneel
                  if (_routePanelOpen) ...[
                    const SizedBox(height: 8),
                    Card(
                      elevation: 5,
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton.icon(
                                    onPressed: () {
                                      setState(() => _pickTarget =
                                          _RoutePickTarget.from);
                                      _showSnack(
                                          'Zoek startpunt A of tik op de kaart.');
                                    },
                                    style: OutlinedButton.styleFrom(
                                      side: _pickTarget == _RoutePickTarget.from
                                          ? BorderSide(
                                              color: scheme.primary, width: 2)
                                          : null,
                                    ),
                                    icon: const Icon(Icons.trip_origin_rounded,
                                        size: 16),
                                    label: Text(
                                      _routeFromLabel.isEmpty
                                          ? 'Kies A (Start)'
                                          : 'A: $_routeFromLabel',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                IconButton.filledTonal(
                                  tooltip: 'Gebruik mijn GPS als A',
                                  onPressed:
                                      _locatingGps ? null : _setRouteFromGps,
                                  icon: const Icon(Icons.my_location_rounded,
                                      size: 18),
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: OutlinedButton.icon(
                                    onPressed: () {
                                      setState(() =>
                                          _pickTarget = _RoutePickTarget.to);
                                      _showSnack(
                                          'Zoek bestemming B of tik op de kaart.');
                                    },
                                    style: OutlinedButton.styleFrom(
                                      side: _pickTarget == _RoutePickTarget.to
                                          ? BorderSide(
                                              color: scheme.primary, width: 2)
                                          : null,
                                    ),
                                    icon:
                                        const Icon(Icons.flag_rounded, size: 16),
                                    label: Text(
                                      _routeToLabel.isEmpty
                                          ? 'Kies B (Doel)'
                                          : 'B: $_routeToLabel',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Expanded(
                                  child: SegmentedButton<RouteTravelMode>(
                                    showSelectedIcon: false,
                                    segments: [
                                      for (final m in RouteTravelMode.values)
                                        ButtonSegment(
                                          value: m,
                                          icon: Icon(m.icon, size: 18),
                                          label: Text(m.label),
                                        ),
                                    ],
                                    selected: {_travelMode},
                                    onSelectionChanged: (sel) {
                                      setState(() => _travelMode = sel.first);
                                      _maybeCalculateRoute();
                                    },
                                  ),
                                ),
                                if (_activeRoute != null ||
                                    _routeFrom != null ||
                                    _routeTo != null) ...[
                                  const SizedBox(width: 6),
                                  IconButton(
                                    tooltip: 'Route wissen',
                                    onPressed: () {
                                      setState(() {
                                        _routeFrom = null;
                                        _routeTo = null;
                                        _routeFromLabel = '';
                                        _routeToLabel = '';
                                        _activeRoute = null;
                                        _pickTarget = _RoutePickTarget.none;
                                      });
                                    },
                                    icon: const Icon(Icons.clear_rounded),
                                  ),
                                ],
                              ],
                            ),
                            if (_calculatingRoute) ...[
                              const SizedBox(height: 8),
                              const LinearProgressIndicator(),
                            ],
                          ],
                        ),
                      ),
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
          child: Column(
            children: [
              FloatingActionButton.small(
                heroTag: 'map_gps',
                tooltip: 'Eigen GPS-locatie',
                onPressed: _locatingGps ? null : _locateMe,
                child: _locatingGps
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.my_location_rounded),
              ),
              const SizedBox(height: 8),
              FloatingActionButton.small(
                heroTag: 'map_zoom_in',
                tooltip: 'Inzoomen',
                onPressed: () {
                  final next = math.min(maxZoom, _currentZoom + 1);
                  _mapController.move(_currentCenter, next);
                },
                child: const Icon(Icons.add_rounded),
              ),
              const SizedBox(height: 6),
              FloatingActionButton.small(
                heroTag: 'map_zoom_out',
                tooltip: 'Uitzoomen',
                onPressed: () {
                  final next = math.max(minZoom, _currentZoom - 1);
                  _mapController.move(_currentCenter, next);
                },
                child: const Icon(Icons.remove_rounded),
              ),
              const SizedBox(height: 6),
              FloatingActionButton.small(
                heroTag: 'map_center',
                tooltip: 'Centreer Nederland',
                onPressed: () {
                  final cfg = appState.manifest?.mapConfig;
                  _mapController.move(
                    LatLng(cfg?.centerLat ?? 52.13, cfg?.centerLng ?? 5.29),
                    cfg?.defaultZoom ?? 7.2,
                  );
                },
                child: const Icon(Icons.center_focus_strong_rounded),
              ),
            ],
          ),
        ),

        // Schaalbalk & OSM-bronvermelding linksonder
        Positioned(
          left: 12,
          bottom: hasBottomCard ? 132 : 20,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerLow.withValues(alpha: 0.92),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: scheme.outlineVariant),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${scaleBar.label} • Zoom ${_currentZoom.toStringAsFixed(1)} • © OpenStreetMap',
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Container(
                  width: scaleBar.widthPx,
                  height: 4,
                  decoration: BoxDecoration(
                    color: scheme.primary,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ],
            ),
          ),
        ),

        // Onderste infokaart: Actieve A→B Route / Meten / Geselecteerde plaats
        if (_activeRoute != null && !_measureMode)
          Positioned(
            left: 12,
            right: 12,
            bottom: 14,
            child: Card(
              elevation: 5,
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: scheme.primary.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(_activeRoute!.mode.icon,
                          color: scheme.primary),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '${_activeRoute!.durationLabel}  •  ${_activeRoute!.distanceLabel}',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            '${_activeRoute!.fromLabel} → ${_activeRoute!.toLabel}'
                            '${_activeRoute!.isOfflineDirectEstimate ? ' • Offline schatting' : ' • OSM-route'}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton.icon(
                      onPressed: _promptSaveActiveRoute,
                      icon: const Icon(Icons.bookmark_add_rounded, size: 18),
                      label: const Text('Opslaan'),
                    ),
                  ],
                ),
              ),
            ),
          )
        else if (_measureMode)
          Positioned(
            left: 12,
            right: 12,
            bottom: 14,
            child: Card(
              elevation: 4,
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: Row(
                  children: [
                    Icon(Icons.straighten_rounded, color: scheme.primary),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _measurePoints.length < 2
                                ? 'Tik op 2 of meer punten op de kaart'
                                : 'Gemeten afstand: ${_formatDistance(_totalMeasuredMeters())}',
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            'Hemelsbreed over ${_measurePoints.length} punt(en)',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (_measurePoints.isNotEmpty)
                      TextButton(
                        onPressed: () =>
                            setState(() => _measurePoints.clear()),
                        child: const Text('Wis'),
                      ),
                  ],
                ),
              ),
            ),
          )
        else if (_selectedPlace != null)
          Positioned(
            left: 12,
            right: 12,
            bottom: 14,
            child: Card(
              elevation: 4,
              child: ListTile(
                leading: Icon(
                  _selectedPlace!.kindIcon,
                  color: _selectedPlace!.kindColor,
                  size: 30,
                ),
                title: Text(
                  _selectedPlace!.name,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  '${_selectedPlace!.subtitle} • '
                  '${_selectedPlace!.lat.toStringAsFixed(4)}, ${_selectedPlace!.lng.toStringAsFixed(4)}',
                ),
                trailing: Wrap(
                  spacing: 4,
                  children: [
                    FilledButton.icon(
                      onPressed: () => _startRouteToPlace(_selectedPlace!),
                      icon: const Icon(Icons.directions_rounded, size: 18),
                      label: const Text('Route'),
                    ),
                    IconButton(
                      onPressed: () => setState(() => _selectedPlace = null),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _LegendRow extends StatelessWidget {
  const _LegendRow({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Container(
            width: 18,
            height: 18,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(5),
              border: Border.all(color: Colors.white24),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(child: Text(label)),
        ],
      ),
    );
  }
}
