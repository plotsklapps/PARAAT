import 'package:flutter/foundation.dart';

import '../data/nl_radio_stations.dart';
import '../models/routing_models.dart';
import '../models/update_item_state.dart';
import '../services/maps/map_download_service.dart';
import '../services/radio/radio_stream_updater.dart';
import '../utils/formatters.dart';
import 'ikredme_app_state.dart';

/// Orkestreert het controleren en bijwerken van alle onderdelen in het
/// Updatecentrum (NL-Alert/KNMI, NOS nieuws, offline kaart, noodlocaties en
/// noodradio-zenderstreams), losgekoppeld van de modal-UI.
class UpdateCenterController extends ChangeNotifier {
  UpdateCenterController({
    required this.appState,
    MapDownloadService? mapService,
    RadioStreamUpdateService? radioUpdateService,
  }) : _ownsMapService = mapService == null,
       _ownsRadioService = radioUpdateService == null,
       _mapService = mapService ?? MapDownloadService(),
       _radioService = radioUpdateService ?? RadioStreamUpdateService();

  final IkRedMeAppState appState;
  final MapDownloadService _mapService;
  final RadioStreamUpdateService _radioService;
  final bool _ownsMapService;
  final bool _ownsRadioService;

  bool _disposed = false;
  bool _checking = true;
  bool _updatingAll = false;
  String? _bannerMessage;
  bool _bannerIsError = false;
  MapReleaseManifest? _remoteManifest;

  UpdateItemState _liveGovState = const UpdateItemState(
    status: UpdateItemStatus.checking,
    subtitle: 'Status controleren...',
  );
  UpdateItemState _newsState = const UpdateItemState(
    status: UpdateItemStatus.checking,
    subtitle: 'Status controleren...',
  );
  UpdateItemState _mapState = const UpdateItemState(
    status: UpdateItemStatus.checking,
    subtitle: 'Status controleren...',
  );
  UpdateItemState _placesState = const UpdateItemState(
    status: UpdateItemStatus.checking,
    subtitle: 'Status controleren...',
  );
  UpdateItemState _radioState = const UpdateItemState(
    status: UpdateItemStatus.checking,
    subtitle: 'Status controleren...',
  );

  bool get checking => _checking;
  bool get updatingAll => _updatingAll;
  String? get bannerMessage => _bannerMessage;
  bool get bannerIsError => _bannerIsError;
  UpdateItemState get liveGovState => _liveGovState;
  UpdateItemState get newsState => _newsState;
  UpdateItemState get mapState => _mapState;
  UpdateItemState get placesState => _placesState;
  UpdateItemState get radioState => _radioState;

  List<UpdateItemState> get _allItems => [
    _liveGovState,
    _newsState,
    _mapState,
    _placesState,
    _radioState,
  ];

  int get pendingCount => _allItems.where((item) => item.needsUpdate).length;

  bool get allUpToDate =>
      !_checking &&
      !_updatingAll &&
      _allItems.every(
        (item) =>
            item.isCompleted || item.status == UpdateItemStatus.unavailable,
      );

  String? _buildPendingSummary() {
    final names = <String>[
      if (_liveGovState.needsUpdate) 'NL-Alert & KNMI',
      if (_newsState.needsUpdate) 'NOS nieuws',
      if (_mapState.needsUpdate) 'offline kaart',
      if (_placesState.needsUpdate) 'noodlocaties',
      if (_radioState.needsUpdate) 'noodradio-zenders',
    ];
    return names.isEmpty ? null : names.join(', ');
  }

  String _formatManifestDate(MapReleaseManifest manifest) {
    final raw = manifest.releasedAt.isNotEmpty
        ? manifest.releasedAt
        : manifest.version;
    final dt = parseReleaseDate(raw);
    if (dt != null) return formatDutchDate(dt);
    return raw;
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> checkAllUpdates() async {
    final live = appState.live;
    final updates = appState.updates;
    final library = appState.library;

    _checking = true;
    _bannerMessage = null;
    _bannerIsError = false;
    _liveGovState = const UpdateItemState(
      status: UpdateItemStatus.checking,
      subtitle: 'Controleren...',
    );
    _newsState = const UpdateItemState(
      status: UpdateItemStatus.checking,
      subtitle: 'Controleren...',
    );
    _mapState = const UpdateItemState(
      status: UpdateItemStatus.checking,
      subtitle: 'Controleren...',
    );
    _placesState = const UpdateItemState(
      status: UpdateItemStatus.checking,
      subtitle: 'Controleren...',
    );
    _radioState = const UpdateItemState(
      status: UpdateItemStatus.checking,
      subtitle: 'Controleren...',
    );
    _notify();

    final localStatus = await _mapService.getLocalStatus();
    MapReleaseManifest? remote;
    var remoteReachable = false;

    try {
      remote = await _mapService.fetchManifest(updates.mapManifestUrl);
      remoteReachable = true;
    } catch (_) {
      remote = null;
      remoteReachable = false;
    }

    if (_disposed) return;

    final now = DateTime.now();

    // 1. NL-Alert & KNMI-meldingen
    final lastLive = live.snapshot.lastSyncedAt;
    final alertsStale =
        live.isOnline != true ||
        lastLive == null ||
        now.difference(lastLive) > const Duration(minutes: 15);
    final liveState = UpdateItemState(
      status: alertsStale
          ? UpdateItemStatus.updateAvailable
          : UpdateItemStatus.upToDate,
      subtitle: lastLive != null
          ? 'Weer- & noodmeldingen • Ververst: ${formatDutchDateTimeShort(lastLive)}'
          : 'Nog niet opgehaald',
      detail: alertsStale ? 'Actuele NL-Alerts & KNMI-meldingen ophalen' : null,
    );

    // 2. NOS Nieuwsberichten (Binnenland)
    final newsCount = live.snapshot.govNews.length;
    final newsStale = alertsStale || newsCount == 0;
    final newsState = UpdateItemState(
      status: newsStale
          ? UpdateItemStatus.updateAvailable
          : UpdateItemStatus.upToDate,
      subtitle: lastLive != null && newsCount > 0
          ? '$newsCount NOS-berichten • Ververst: ${formatDutchDateTimeShort(lastLive)}'
          : 'Nog geen berichten gesynchroniseerd',
      detail: newsStale ? 'Laatste NOS Binnenland-berichten ophalen' : null,
    );

    // 3. Offline kaart van Nederland (1× per kwartaal)
    final lastMapDate = localStatus.exists
        ? formatDutchDate(
            updates.downloadedMapDate,
            fallback: updates.downloadedMapVersion ?? 'Onbekend',
          )
        : 'Nog niet gedownload';
    final UpdateItemState mapState;
    if (!_mapService.supportsLocalDownload) {
      mapState = const UpdateItemState(
        status: UpdateItemStatus.unavailable,
        subtitle: 'Alleen beschikbaar in de mobiele of desktop-app',
      );
    } else if (!remoteReachable || remote == null) {
      mapState = UpdateItemState(
        status: localStatus.exists
            ? UpdateItemStatus.upToDate
            : UpdateItemStatus.unavailable,
        subtitle: localStatus.exists
            ? 'Laatste kaartupdate: $lastMapDate (${localStatus.sizeLabel})'
            : 'Nog niet gedownload • Verbind met internet om te controleren',
      );
    } else {
      final mapUpToDate =
          localStatus.exists && updates.downloadedMapVersion == remote.version;
      mapState = UpdateItemState(
        status: mapUpToDate
            ? UpdateItemStatus.upToDate
            : UpdateItemStatus.updateAvailable,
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

    // 4. Nederlandse noodlocaties (1× per kwartaal)
    final placesCount = library.emergencyPois.length;
    final lastPlacesDate = formatDutchDate(
      updates.downloadedPlacesDate,
      fallback: 'Ingebouwde basislijst',
    );
    final UpdateItemState placesState;
    if (!_mapService.supportsLocalDownload) {
      placesState = UpdateItemState(
        status: UpdateItemStatus.upToDate,
        subtitle: '$placesCount noodlocaties beschikbaar',
      );
    } else if (remote != null && remote.placesUrl.isNotEmpty) {
      final placesUpToDate =
          updates.downloadedPlacesVersion == remote.version ||
          (updates.downloadedMapVersion == remote.version &&
              updates.downloadedPlacesVersion != null);
      placesState = UpdateItemState(
        status: placesUpToDate
            ? UpdateItemStatus.upToDate
            : UpdateItemStatus.updateAvailable,
        subtitle: placesUpToDate
            ? '$placesCount locaties • Laatste update: $lastPlacesDate'
            : 'Huidige lijst: $lastPlacesDate • Nieuw: ${_formatManifestDate(remote)}',
        detail: placesUpToDate
            ? null
            : 'Actuele ziekenhuizen, AED’s & apotheken (${remote.placesSizeLabel})',
      );
    } else {
      placesState = UpdateItemState(
        status: UpdateItemStatus.upToDate,
        subtitle: '$placesCount Nederlandse noodlocaties klaar voor gebruik',
      );
    }

    // 5. Noodradio zenderstreams (kwartaal-manifest + periodieke streamcheck)
    final lastRadioDate = updates.radioStreamsDate;
    final radioDateLabel = formatDutchDate(lastRadioDate);
    final hasRemoteRadioUpdate =
        remote != null &&
        remote.radioStreamsUrl.isNotEmpty &&
        updates.radioStreamsVersion != remote.version;
    final radioCheckStale =
        lastRadioDate == null ||
        now.difference(lastRadioDate) > const Duration(days: 90);
    final radioNeedsUpdate = hasRemoteRadioUpdate || radioCheckStale;
    final radioState = UpdateItemState(
      status: radioNeedsUpdate
          ? UpdateItemStatus.updateAvailable
          : UpdateItemStatus.upToDate,
      subtitle:
          '${IkRedMeRadioStations.all.length} publieke & regionale zenders • Laatste controle: $radioDateLabel',
      detail: hasRemoteRadioUpdate
          ? 'Nieuwe kwartaal-zenderlijst van ${_formatManifestDate(remote)}'
          : (radioCheckStale
                ? 'Controleer bereikbaarheid van alle Nederlandse noodzenders'
                : null),
    );

    _remoteManifest = remote;
    _liveGovState = liveState;
    _newsState = newsState;
    _mapState = mapState;
    _placesState = placesState;
    _radioState = radioState;
    _checking = false;
    if (!remoteReachable) {
      _bannerMessage = 'Geen internetverbinding — alleen lokale status wordt getoond. Verbind met wifi of mobiel netwerk om updates op te halen.';
      _bannerIsError = false;
    }
    _notify();

    updates.setPendingStatus(
      count: pendingCount,
      summary: _buildPendingSummary(),
    );
  }

  Future<void> updateAllPending() async {
    if (_updatingAll || _checking) return;
    final live = appState.live;
    final updates = appState.updates;
    final library = appState.library;
    final remote = _remoteManifest;

    _updatingAll = true;
    _bannerMessage = null;
    _bannerIsError = false;
    _notify();

    var failures = 0;

    // 1 & 2. NL-Alert, KNMI & NOS Nieuwsberichten verversen
    if (_liveGovState.needsUpdate || _newsState.needsUpdate) {
      final updateAlerts = _liveGovState.needsUpdate;
      final updateNews = _newsState.needsUpdate;
      if (updateAlerts) {
        _liveGovState = _liveGovState.copyWith(
          status: UpdateItemStatus.updating,
          detail: 'NL-Alert & KNMI-meldingen ophalen...',
          clearProgress: true,
        );
      }
      if (updateNews) {
        _newsState = _newsState.copyWith(
          status: UpdateItemStatus.updating,
          detail: 'Laatste NOS-nieuwsberichten synchroniseren...',
          clearProgress: true,
        );
      }
      _notify();

      await live.refresh();
      if (_disposed) return;

      if (live.isOnline == true) {
        final ts = live.snapshot.lastSyncedAt;
        final fetchedNews = live.snapshot.govNews.length;
        if (updateAlerts) {
          _liveGovState = UpdateItemState(
            status: UpdateItemStatus.done,
            subtitle: ts != null
                ? 'Weer- & noodmeldingen • Bijgewerkt op ${formatDutchDateTimeShort(ts)}'
                : 'Zojuist bijgewerkt',
          );
        }
        if (updateNews) {
          _newsState = UpdateItemState(
            status: UpdateItemStatus.done,
            subtitle: ts != null
                ? '$fetchedNews NOS-berichten • Gesynchroniseerd om ${formatHourMinute(ts)}'
                : '$fetchedNews NOS-berichten gesynchroniseerd',
          );
        }
      } else {
        failures++;
        if (updateAlerts) {
          _liveGovState = _liveGovState.copyWith(
            status: UpdateItemStatus.error,
            detail: 'Geen internetverbinding om meldingen op te halen.',
          );
        }
        if (updateNews) {
          _newsState = _newsState.copyWith(
            status: UpdateItemStatus.error,
            detail:
                'Geen internetverbinding om NOS-berichten te synchroniseren.',
          );
        }
      }
      _notify();
    }

    // 3. Offline kaart van Nederland
    if (_mapState.needsUpdate &&
        remote != null &&
        _mapService.supportsLocalDownload) {
      _mapState = _mapState.copyWith(
        status: UpdateItemStatus.updating,
        detail: 'Voorbereiden van kaartdownload (${remote.sizeLabel})...',
        progress: 0,
      );
      _notify();
      try {
        final status = await _mapService.downloadMap(
          remote,
          onProgress: (progress, received, total) {
            if (_disposed) return;
            _mapState = _mapState.copyWith(
              status: UpdateItemStatus.updating,
              progress: progress > 0 ? progress : null,
              detail: total > 0
                  ? '${(progress * 100).round()}% • ${formatMegabytes(received)} / ${formatMegabytes(total)}'
                  : '${formatMegabytes(received)} gedownload...',
            );
            _notify();
          },
        );
        await updates.setDownloadedMapVersion(
          remote.version,
          releasedAt: remote.releasedAt,
        );
        if (_disposed) return;
        _mapState = UpdateItemState(
          status: UpdateItemStatus.done,
          subtitle:
              'Laatste kaartupdate: ${_formatManifestDate(remote)} (${status.sizeLabel})',
        );
      } catch (_) {
        failures++;
        if (_disposed) return;
        _mapState = _mapState.copyWith(
          status: UpdateItemStatus.error,
          detail: 'Download mislukt. Controleer internetverbinding en opslagruimte.',
          clearProgress: true,
        );
      }
      _notify();
    }

    // 4. Nederlandse noodlocaties
    if (_placesState.needsUpdate &&
        remote != null &&
        remote.placesUrl.isNotEmpty &&
        _mapService.supportsLocalDownload) {
      _placesState = _placesState.copyWith(
        status: UpdateItemStatus.updating,
        detail: 'Actuele ziekenhuizen, AED’s en apotheken downloaden...',
        clearProgress: true,
      );
      _notify();
      try {
        final count = await _mapService.downloadPlaces(remote.placesUrl);
        await library.reloadPlacesFromLocal(mapService: _mapService);
        await updates.setDownloadedPlacesVersion(
          remote.version,
          releasedAt: remote.releasedAt,
        );
        if (_disposed) return;
        _placesState = UpdateItemState(
          status: UpdateItemStatus.done,
          subtitle:
              '$count noodlocaties bijgewerkt (${_formatManifestDate(remote)})',
        );
      } catch (_) {
        failures++;
        if (_disposed) return;
        _placesState = _placesState.copyWith(
          status: UpdateItemStatus.error,
          detail: 'Kon noodlocaties nu niet bijwerken.',
        );
      }
      _notify();
    }

    // 5. Noodradio stream-URL's
    if (_radioState.needsUpdate) {
      _radioState = _radioState.copyWith(
        status: UpdateItemStatus.updating,
        detail:
            'Zenderstreams controleren (0/${IkRedMeRadioStations.all.length})...',
        progress: 0,
      );
      _notify();
      try {
        final summary = await _radioService.updateAndVerify(
          remoteUrl: remote?.radioStreamsUrl ?? '',
          currentOverrides: updates.radioStreamOverrides,
          onProgress: (checked, total) {
            if (_disposed) return;
            _radioState = _radioState.copyWith(
              status: UpdateItemStatus.updating,
              progress: total > 0 ? checked / total : null,
              detail: 'Zenderstreams controleren ($checked/$total)...',
            );
            _notify();
          },
        );
        if (_disposed) return;
        if (summary.reachableStations == 0) {
          failures++;
          _radioState = _radioState.copyWith(
            status: UpdateItemStatus.error,
            detail: 'Geen internetverbinding om zenderstreams te controleren.',
            clearProgress: true,
          );
        } else {
          await updates.applyRadioStreamUpdate(
            overrides: summary.updatedOverrides,
            version: summary.remoteVersion ?? remote?.version,
            releasedAt: summary.releasedAt ?? remote?.releasedAt,
          );
          if (_disposed) return;
          final note = summary.unreachableNames.isEmpty
              ? '${summary.reachableStations}/${summary.totalStations} Nederlandse zenders gecontroleerd en actief'
              : '${summary.reachableStations}/${summary.totalStations} zenders actief '
                    '(tijdelijk onbereikbaar: ${summary.unreachableNames.take(2).join(', ')})';
          _radioState = UpdateItemState(
            status: UpdateItemStatus.done,
            subtitle: note,
          );
        }
      } catch (_) {
        failures++;
        if (_disposed) return;
        _radioState = _radioState.copyWith(
          status: UpdateItemStatus.error,
          detail: 'Controle van zenderstreams mislukt.',
          clearProgress: true,
        );
      }
      _notify();
    }

    if (_disposed) return;
    _updatingAll = false;
    if (failures == 0) {
      _bannerMessage = 'Alle updates zijn succesvol bijgewerkt!';
      _bannerIsError = false;
    } else {
      _bannerMessage = 'Een of meer onderdelen konden niet worden bijgewerkt. Controleer je internetverbinding en probeer opnieuw.';
      _bannerIsError = true;
    }
    _notify();

    updates.setPendingStatus(
      count: pendingCount,
      summary: _buildPendingSummary(),
    );
  }

  @override
  void dispose() {
    _disposed = true;
    if (_ownsMapService) _mapService.dispose();
    if (_ownsRadioService) _radioService.dispose();
    super.dispose();
  }
}
