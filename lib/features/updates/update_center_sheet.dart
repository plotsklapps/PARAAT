import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/app_state.dart';
import '../../core/data/nl_radio_stations.dart';
import '../../core/maps/map_download_service.dart';
import '../../core/models/routing_models.dart';
import '../../core/services/radio_stream_updater.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/paraat_bottom_sheet.dart';
import '../../core/widgets/paraat_common_widgets.dart';

/// Opent het gecentraliseerde PARAAT Updatecentrum als ModalBottomSheet.
///
/// Controleert automatisch welke onderdelen een update nodig hebben (KNMI &
/// Rijksoverheid, Offline kaart van Nederland, Noodlocaties en Noodradio
/// zenderstreams) en werkt met 1 knop uitsluitend verouderde onderdelen bij.
Future<void> showParaatUpdateCenterSheet(
  BuildContext context, {
  MapDownloadService? mapService,
  RadioStreamUpdateService? radioUpdateService,
}) {
  return showParaatModalBottomSheet<void>(
    context: context,
    builder: (_) => _ParaatUpdateCenterSheet(
      mapService: mapService,
      radioUpdateService: radioUpdateService,
    ),
  );
}

enum _UpdateItemStatus {
  checking,
  upToDate,
  updateAvailable,
  updating,
  done,
  error,
  unavailable,
}

class _UpdateItemState {
  const _UpdateItemState({
    required this.status,
    required this.subtitle,
    this.detail,
    this.progress,
  });

  final _UpdateItemStatus status;
  final String subtitle;
  final String? detail;
  final double? progress;

  bool get needsUpdate =>
      status == _UpdateItemStatus.updateAvailable ||
      status == _UpdateItemStatus.error;

  bool get isCompleted =>
      status == _UpdateItemStatus.upToDate || status == _UpdateItemStatus.done;

  _UpdateItemState copyWith({
    _UpdateItemStatus? status,
    String? subtitle,
    String? detail,
    double? progress,
    bool clearDetail = false,
    bool clearProgress = false,
  }) {
    return _UpdateItemState(
      status: status ?? this.status,
      subtitle: subtitle ?? this.subtitle,
      detail: clearDetail ? null : (detail ?? this.detail),
      progress: clearProgress ? null : (progress ?? this.progress),
    );
  }
}

class _ParaatUpdateCenterSheet extends StatefulWidget {
  const _ParaatUpdateCenterSheet({this.mapService, this.radioUpdateService});

  final MapDownloadService? mapService;
  final RadioStreamUpdateService? radioUpdateService;

  @override
  State<_ParaatUpdateCenterSheet> createState() =>
      _ParaatUpdateCenterSheetState();
}

class _ParaatUpdateCenterSheetState extends State<_ParaatUpdateCenterSheet> {
  late final MapDownloadService _mapService;
  late final RadioStreamUpdateService _radioService;
  late final bool _ownsMapService;
  late final bool _ownsRadioService;

  bool _initialized = false;
  bool _checking = true;
  bool _updatingAll = false;
  bool _removingMap = false;
  String? _bannerMessage;
  bool _bannerIsError = false;

  DownloadedMapStatus _localMapStatus = const DownloadedMapStatus(
    exists: false,
  );
  MapReleaseManifest? _remoteManifest;

  _UpdateItemState _liveGovState = const _UpdateItemState(
    status: _UpdateItemStatus.checking,
    subtitle: 'Status controleren...',
  );
  _UpdateItemState _mapState = const _UpdateItemState(
    status: _UpdateItemStatus.checking,
    subtitle: 'Status controleren...',
  );
  _UpdateItemState _placesState = const _UpdateItemState(
    status: _UpdateItemStatus.checking,
    subtitle: 'Status controleren...',
  );
  _UpdateItemState _radioState = const _UpdateItemState(
    status: _UpdateItemStatus.checking,
    subtitle: 'Status controleren...',
  );

  @override
  void initState() {
    super.initState();
    _ownsMapService = widget.mapService == null;
    _ownsRadioService = widget.radioUpdateService == null;
    _mapService = widget.mapService ?? MapDownloadService();
    _radioService = widget.radioUpdateService ?? RadioStreamUpdateService();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      _initialized = true;
      unawaited(_checkAllUpdates());
    }
  }

  @override
  void dispose() {
    if (_ownsMapService) _mapService.dispose();
    if (_ownsRadioService) _radioService.dispose();
    super.dispose();
  }

  List<_UpdateItemState> get _allItems => [
    _liveGovState,
    _mapState,
    _placesState,
    _radioState,
  ];

  int get _pendingCount => _allItems.where((item) => item.needsUpdate).length;

  String? _buildPendingSummary() {
    final names = <String>[
      if (_liveGovState.needsUpdate) 'KNMI & NL-Alert',
      if (_mapState.needsUpdate) 'offline kaart',
      if (_placesState.needsUpdate) 'noodlocaties',
      if (_radioState.needsUpdate) 'noodradio-zenders',
    ];
    return names.isEmpty ? null : names.join(', ');
  }

  bool get _allUpToDate =>
      !_checking &&
      !_updatingAll &&
      _allItems.every(
        (item) =>
            item.isCompleted || item.status == _UpdateItemStatus.unavailable,
      );

  String _formatManifestDate(MapReleaseManifest manifest) {
    final raw = manifest.releasedAt.isNotEmpty
        ? manifest.releasedAt
        : manifest.version;
    final dt = DateTime.tryParse(raw.trim().replaceAll('.', '-'));
    if (dt != null) return formatDutchDate(dt);
    return raw;
  }

  Future<void> _checkAllUpdates() async {
    final appState = ParaatScope.of(context);
    setState(() {
      _checking = true;
      _bannerMessage = null;
      _bannerIsError = false;
      _liveGovState = const _UpdateItemState(
        status: _UpdateItemStatus.checking,
        subtitle: 'Controleren...',
      );
      _mapState = const _UpdateItemState(
        status: _UpdateItemStatus.checking,
        subtitle: 'Controleren...',
      );
      _placesState = const _UpdateItemState(
        status: _UpdateItemStatus.checking,
        subtitle: 'Controleren...',
      );
      _radioState = const _UpdateItemState(
        status: _UpdateItemStatus.checking,
        subtitle: 'Controleren...',
      );
    });

    final localStatus = await _mapService.getLocalStatus();
    MapReleaseManifest? remote;
    var remoteReachable = false;

    try {
      remote = await _mapService.fetchManifest(appState.mapManifestUrl);
      remoteReachable = true;
    } catch (_) {
      remote = null;
      remoteReachable = false;
    }

    if (!mounted) return;

    final now = DateTime.now();

    // 1. KNMI & Rijksoverheid
    final lastLive = appState.liveSnapshot.lastSyncedAt;
    final liveStale =
        appState.isOnline != true ||
        lastLive == null ||
        now.difference(lastLive) > const Duration(minutes: 15);
    final liveState = _UpdateItemState(
      status: liveStale
          ? _UpdateItemStatus.updateAvailable
          : _UpdateItemStatus.upToDate,
      subtitle: lastLive != null
          ? 'Laatste verversing: ${formatDutchDateTimeShort(lastLive)}'
          : 'Nog niet ververst',
      detail: liveStale ? 'Nieuwe meldingen ophalen' : null,
    );

    // 2. Offline kaart van Nederland (1× per kwartaal)
    final lastMapDate = localStatus.exists
        ? formatDutchDate(
            appState.downloadedMapDate,
            fallback: appState.downloadedMapVersion ?? 'Onbekend',
          )
        : 'Nog niet gedownload';
    final _UpdateItemState mapState;
    if (!_mapService.supportsLocalDownload) {
      mapState = const _UpdateItemState(
        status: _UpdateItemStatus.unavailable,
        subtitle: 'Alleen beschikbaar in de mobiele of desktop-app',
      );
    } else if (!remoteReachable || remote == null) {
      mapState = _UpdateItemState(
        status: localStatus.exists
            ? _UpdateItemStatus.upToDate
            : _UpdateItemStatus.unavailable,
        subtitle: localStatus.exists
            ? 'Laatste kaartupdate: $lastMapDate (${localStatus.sizeLabel})'
            : 'Nog niet gedownload • Verbind met internet om te controleren',
      );
    } else {
      final mapUpToDate =
          localStatus.exists && appState.downloadedMapVersion == remote.version;
      mapState = _UpdateItemState(
        status: mapUpToDate
            ? _UpdateItemStatus.upToDate
            : _UpdateItemStatus.updateAvailable,
        subtitle: mapUpToDate
            ? 'Laatste kaartupdate: $lastMapDate (${localStatus.sizeLabel})'
            : (localStatus.exists
                  ? 'Huidige kaart: $lastMapDate • Nieuw: ${_formatManifestDate(remote)}'
                  : 'Nog niet gedownload • Versie van ${_formatManifestDate(remote)}'),
        detail: mapUpToDate
            ? null
            : 'Download van ${remote.sizeLabel} (aanbevolen via wifi)',
      );
    }

    // 3. Nederlandse noodlocaties (1× per kwartaal)
    final placesCount = appState.emergencyPois.length;
    final lastPlacesDate = formatDutchDate(
      appState.downloadedPlacesDate,
      fallback: 'Ingebouwde basislijst',
    );
    final _UpdateItemState placesState;
    if (!_mapService.supportsLocalDownload) {
      placesState = _UpdateItemState(
        status: _UpdateItemStatus.upToDate,
        subtitle: '$placesCount noodlocaties beschikbaar',
      );
    } else if (remote != null && remote.placesUrl.isNotEmpty) {
      final placesUpToDate =
          appState.downloadedPlacesVersion == remote.version ||
          (appState.downloadedMapVersion == remote.version &&
              appState.downloadedPlacesVersion != null);
      placesState = _UpdateItemState(
        status: placesUpToDate
            ? _UpdateItemStatus.upToDate
            : _UpdateItemStatus.updateAvailable,
        subtitle: placesUpToDate
            ? '$placesCount locaties • Laatste update: $lastPlacesDate'
            : 'Huidige lijst: $lastPlacesDate • Nieuw: ${_formatManifestDate(remote)}',
        detail: placesUpToDate
            ? null
            : 'Actuele ziekenhuizen, AED’s & apotheken (${remote.placesSizeLabel})',
      );
    } else {
      placesState = _UpdateItemState(
        status: _UpdateItemStatus.upToDate,
        subtitle: '$placesCount Nederlandse noodlocaties klaar voor gebruik',
      );
    }

    // 4. Noodradio zenderstreams (kwartaal-manifest + periodieke streamcheck)
    final lastRadioDate = appState.radioStreamsDate;
    final radioDateLabel = formatDutchDate(lastRadioDate);
    final hasRemoteRadioUpdate =
        remote != null &&
        remote.radioStreamsUrl.isNotEmpty &&
        appState.radioStreamsVersion != remote.version;
    final radioCheckStale =
        lastRadioDate == null ||
        now.difference(lastRadioDate) > const Duration(days: 90);
    final radioNeedsUpdate = hasRemoteRadioUpdate || radioCheckStale;
    final radioState = _UpdateItemState(
      status: radioNeedsUpdate
          ? _UpdateItemStatus.updateAvailable
          : _UpdateItemStatus.upToDate,
      subtitle:
          '${ParaatRadioStations.all.length} publieke & regionale zenders • Laatste controle: $radioDateLabel',
      detail: hasRemoteRadioUpdate
          ? 'Nieuwe kwartaal-zenderlijst van ${_formatManifestDate(remote)}'
          : (radioCheckStale
                ? 'Controleer bereikbaarheid van alle Nederlandse noodzenders'
                : null),
    );

    setState(() {
      _localMapStatus = localStatus;
      _remoteManifest = remote;
      _liveGovState = liveState;
      _mapState = mapState;
      _placesState = placesState;
      _radioState = radioState;
      _checking = false;
      if (!remoteReachable) {
        _bannerMessage = 'Geen internetverbinding — alleen lokale status wordt getoond. Verbind met wifi of mobiel netwerk om updates op te halen.';
        _bannerIsError = false;
      }
    });

    appState.setPendingUpdateStatus(
      count: _pendingCount,
      summary: _buildPendingSummary(),
    );
  }

  Future<void> _updateAllPending() async {
    if (_updatingAll || _checking) return;
    final appState = ParaatScope.of(context);
    final remote = _remoteManifest;

    setState(() {
      _updatingAll = true;
      _bannerMessage = null;
      _bannerIsError = false;
    });

    var failures = 0;

    // 1. KNMI & Rijksoverheid verversen (alleen als update nodig is)
    if (_liveGovState.needsUpdate) {
      setState(() {
        _liveGovState = _liveGovState.copyWith(
          status: _UpdateItemStatus.updating,
          detail: 'KNMI-waarschuwingen & Rijksoverheid ophalen...',
          clearProgress: true,
        );
      });
      await appState.refreshLiveData();
      if (!mounted) return;
      if (appState.isOnline == true) {
        final ts = appState.liveSnapshot.lastSyncedAt;
        setState(() {
          _liveGovState = _UpdateItemState(
            status: _UpdateItemStatus.done,
            subtitle: ts != null
                ? 'Bijgewerkt op ${formatDutchDateTimeShort(ts)}'
                : 'Zojuist bijgewerkt',
          );
        });
      } else {
        failures++;
        setState(() {
          _liveGovState = _liveGovState.copyWith(
            status: _UpdateItemStatus.error,
            detail: 'Geen internetverbinding om meldingen op te halen.',
          );
        });
      }
    }

    // 2. Offline kaart van Nederland (alleen als update nodig is)
    if (_mapState.needsUpdate &&
        remote != null &&
        _mapService.supportsLocalDownload) {
      setState(() {
        _mapState = _mapState.copyWith(
          status: _UpdateItemStatus.updating,
          detail: 'Voorbereiden van kaartdownload (${remote.sizeLabel})...',
          progress: 0,
        );
      });
      try {
        final status = await _mapService.downloadMap(
          remote,
          onProgress: (progress, received, total) {
            if (!mounted) return;
            setState(() {
              _mapState = _mapState.copyWith(
                status: _UpdateItemStatus.updating,
                progress: progress > 0 ? progress : null,
                detail: total > 0
                    ? '${(progress * 100).round()}% • ${formatMegabytes(received)} / ${formatMegabytes(total)}'
                    : '${formatMegabytes(received)} gedownload...',
              );
            });
          },
        );
        await appState.setDownloadedMapVersion(
          remote.version,
          releasedAt: remote.releasedAt,
        );
        if (!mounted) return;
        setState(() {
          _localMapStatus = status;
          _mapState = _UpdateItemState(
            status: _UpdateItemStatus.done,
            subtitle:
                'Laatste kaartupdate: ${_formatManifestDate(remote)} (${status.sizeLabel})',
          );
        });
      } catch (_) {
        failures++;
        if (!mounted) return;
        setState(() {
          _mapState = _mapState.copyWith(
            status: _UpdateItemStatus.error,
            detail: 'Download mislukt. Controleer internetverbinding en opslagruimte.',
            clearProgress: true,
          );
        });
      }
    }

    // 3. Nederlandse noodlocaties (alleen als update nodig is)
    if (_placesState.needsUpdate &&
        remote != null &&
        remote.placesUrl.isNotEmpty &&
        _mapService.supportsLocalDownload) {
      setState(() {
        _placesState = _placesState.copyWith(
          status: _UpdateItemStatus.updating,
          detail: 'Actuele ziekenhuizen, AED’s en apotheken downloaden...',
          clearProgress: true,
        );
      });
      try {
        final count = await _mapService.downloadPlaces(remote.placesUrl);
        await appState.reloadPlacesFromLocal(mapService: _mapService);
        await appState.setDownloadedPlacesVersion(
          remote.version,
          releasedAt: remote.releasedAt,
        );
        if (!mounted) return;
        setState(() {
          _placesState = _UpdateItemState(
            status: _UpdateItemStatus.done,
            subtitle:
                '$count noodlocaties bijgewerkt (${_formatManifestDate(remote)})',
          );
        });
      } catch (_) {
        failures++;
        if (!mounted) return;
        setState(() {
          _placesState = _placesState.copyWith(
            status: _UpdateItemStatus.error,
            detail: 'Kon noodlocaties nu niet bijwerken.',
          );
        });
      }
    }

    // 4. Noodradio stream-URL's (alleen als update of kwartaalcontrole nodig is)
    if (_radioState.needsUpdate) {
      setState(() {
        _radioState = _radioState.copyWith(
          status: _UpdateItemStatus.updating,
          detail:
              'Zenderstreams controleren (0/${ParaatRadioStations.all.length})...',
          progress: 0,
        );
      });
      try {
        final summary = await _radioService.updateAndVerify(
          remoteUrl: remote?.radioStreamsUrl ?? '',
          currentOverrides: appState.radioStreamOverrides,
          onProgress: (checked, total) {
            if (!mounted) return;
            setState(() {
              _radioState = _radioState.copyWith(
                status: _UpdateItemStatus.updating,
                progress: total > 0 ? checked / total : null,
                detail: 'Zenderstreams controleren ($checked/$total)...',
              );
            });
          },
        );
        if (!mounted) return;
        if (summary.reachableStations == 0) {
          failures++;
          setState(() {
            _radioState = _radioState.copyWith(
              status: _UpdateItemStatus.error,
              detail:
                  'Geen internetverbinding om zenderstreams te controleren.',
              clearProgress: true,
            );
          });
        } else {
          await appState.applyRadioStreamUpdate(
            overrides: summary.updatedOverrides,
            version: summary.remoteVersion ?? remote?.version,
            releasedAt: summary.releasedAt ?? remote?.releasedAt,
          );
          if (!mounted) return;
          final note = summary.unreachableNames.isEmpty
              ? '${summary.reachableStations}/${summary.totalStations} Nederlandse zenders gecontroleerd en actief'
              : '${summary.reachableStations}/${summary.totalStations} zenders actief '
                    '(tijdelijk onbereikbaar: ${summary.unreachableNames.take(2).join(', ')})';
          setState(() {
            _radioState = _UpdateItemState(
              status: _UpdateItemStatus.done,
              subtitle: note,
            );
          });
        }
      } catch (_) {
        failures++;
        if (!mounted) return;
        setState(() {
          _radioState = _radioState.copyWith(
            status: _UpdateItemStatus.error,
            detail: 'Controle van zenderstreams mislukt.',
            clearProgress: true,
          );
        });
      }
    }

    if (!mounted) return;
    setState(() {
      _updatingAll = false;
      if (failures == 0) {
        _bannerMessage = 'Alle updates zijn succesvol bijgewerkt!';
        _bannerIsError = false;
      } else {
        _bannerMessage = 'Een of meer onderdelen konden niet worden bijgewerkt. Controleer je internetverbinding en probeer opnieuw.';
        _bannerIsError = true;
      }
    });
    appState.setPendingUpdateStatus(
      count: _pendingCount,
      summary: _buildPendingSummary(),
    );
  }

  Future<void> _removeDownloadedMap() async {
    final appState = ParaatScope.of(context);
    setState(() => _removingMap = true);
    try {
      await _mapService.deleteDownloadedMap();
      await appState.setDownloadedMapVersion(null);
      await _checkAllUpdates();
      if (!mounted) return;
      setState(() {
        _bannerMessage = 'Gedownloade kaart verwijderd. De compacte basiskaart van Nederland is weer actief.';
        _bannerIsError = false;
      });
    } finally {
      if (mounted) setState(() => _removingMap = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final pending = _pendingCount;

    return ParaatBottomSheetFrame(
      icon: Icons.system_update_alt_rounded,
      title: 'Updates voor PARAAT',
      subtitle: 'Offline kaart, noodlocaties & radiozenders worden 1× per kwartaal vernieuwd',
      footer: Row(
        children: [
          if (pending > 0 || _updatingAll)
            Expanded(
              child: FilledButton.icon(
                onPressed: (_checking || _updatingAll || _removingMap)
                    ? null
                    : _updateAllPending,
                icon: _updatingAll
                    ? ParaatButtonSpinner(size: 18, color: scheme.onPrimary)
                    : const Icon(Icons.download_rounded),
                label: Text(
                  _updatingAll
                      ? 'Bezig met bijwerken...'
                      : 'Werk updates bij ($pending)',
                ),
              ),
            )
          else
            Expanded(
              child: OutlinedButton.icon(
                onPressed: (_checking || _updatingAll || _removingMap)
                    ? null
                    : _checkAllUpdates,
                icon: _checking
                    ? const ParaatButtonSpinner(size: 18)
                    : const Icon(Icons.refresh_rounded),
                label: Text(
                  _checking ? 'Controleren...' : 'Opnieuw controleren',
                ),
              ),
            ),
        ],
      ),
      body: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_checking) ...[
            const ParaatInlineLoadingBanner(
              message: 'Controleren welke onderdelen een update klaar hebben staan...',
            ),
            const SizedBox(height: 12),
          ] else if (_allUpToDate && _bannerMessage == null) ...[
            Card(
              color: const Color(0xFF1B5E20).withValues(alpha: 0.16),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    const Icon(
                      Icons.check_circle_rounded,
                      color: Color(0xFF2E7D32),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Alles is up-to-date! Alle onderdelen op dit toestel zijn actueel.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],

          _UpdateRowCard(
            icon: Icons.wb_cloudy_rounded,
            title: 'KNMI & Rijksoverheid',
            state: _liveGovState,
          ),
          const SizedBox(height: 8),
          _UpdateRowCard(
            icon: Icons.map_rounded,
            title: 'Offline kaart van Nederland',
            state: _mapState,
            trailingAction:
                (_localMapStatus.exists && !_updatingAll && !_checking)
                ? IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: 'Verwijder gedownloade kaart',
                    onPressed: _removingMap ? null : _removeDownloadedMap,
                    icon: _removingMap
                        ? const ParaatButtonSpinner(size: 16)
                        : Icon(
                            Icons.delete_outline_rounded,
                            size: 20,
                            color: scheme.onSurfaceVariant,
                          ),
                  )
                : null,
          ),
          const SizedBox(height: 8),
          _UpdateRowCard(
            icon: Icons.place_rounded,
            title: 'Nederlandse noodlocaties',
            state: _placesState,
          ),
          const SizedBox(height: 8),
          _UpdateRowCard(
            icon: Icons.radio_rounded,
            title: 'Noodradio zenderstreams',
            state: _radioState,
          ),

          const SizedBox(height: 10),
          Text(
            'Tip: haal kwartaalupdates binnen zolang je internet (bij voorkeur wifi) hebt, zodat alles offline voor je klaarstaat.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),

          if (_bannerMessage != null) ...[
            const SizedBox(height: 12),
            Card(
              color: _bannerIsError
                  ? scheme.errorContainer.withValues(alpha: 0.45)
                  : scheme.secondaryContainer,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Text(
                  _bannerMessage!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: _bannerIsError
                        ? scheme.onErrorContainer
                        : scheme.onSecondaryContainer,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _UpdateRowCard extends StatelessWidget {
  const _UpdateRowCard({
    required this.icon,
    required this.title,
    required this.state,
    this.trailingAction,
  });

  final IconData icon;
  final String title;
  final _UpdateItemState state;
  final Widget? trailingAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    final Widget statusLeading;
    final String statusTag;
    final Color tagColor;

    switch (state.status) {
      case _UpdateItemStatus.checking:
        statusLeading = const ParaatButtonSpinner(size: 18);
        statusTag = 'Controleren';
        tagColor = scheme.onSurfaceVariant;
      case _UpdateItemStatus.updating:
        statusLeading = const ParaatButtonSpinner(size: 18);
        statusTag = 'Bezig...';
        tagColor = scheme.primary;
      case _UpdateItemStatus.upToDate:
      case _UpdateItemStatus.done:
        statusLeading = const Icon(
          Icons.check_circle_rounded,
          color: Color(0xFF2E7D32),
          size: 22,
        );
        statusTag = state.status == _UpdateItemStatus.done
            ? 'Bijgewerkt'
            : 'Actueel';
        tagColor = const Color(0xFF2E7D32);
      case _UpdateItemStatus.updateAvailable:
        statusLeading = Icon(
          Icons.arrow_circle_down_rounded,
          color: scheme.primary,
          size: 22,
        );
        statusTag = 'Update klaar';
        tagColor = scheme.primary;
      case _UpdateItemStatus.error:
        statusLeading = Icon(
          Icons.error_rounded,
          color: scheme.error,
          size: 22,
        );
        statusTag = 'Mislukt';
        tagColor = scheme.error;
      case _UpdateItemStatus.unavailable:
        statusLeading = Icon(
          Icons.remove_circle_outline_rounded,
          color: scheme.outline,
          size: 20,
        );
        statusTag = 'Offline';
        tagColor = scheme.onSurfaceVariant;
    }

    return Card(
      color: state.status == _UpdateItemStatus.updating
          ? scheme.primaryContainer.withValues(alpha: 0.25)
          : scheme.surfaceContainerLow,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 20, color: scheme.onSurfaceVariant),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        state.subtitle,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                ?trailingAction,
                const SizedBox(width: 6),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    statusLeading,
                    const SizedBox(height: 2),
                    Text(
                      statusTag,
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: tagColor,
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            if (state.detail != null) ...[
              const SizedBox(height: 6),
              Text(
                state.detail!,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: state.status == _UpdateItemStatus.error
                      ? scheme.error
                      : scheme.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            if (state.status == _UpdateItemStatus.updating) ...[
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  minHeight: 6,
                  value: state.progress,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
