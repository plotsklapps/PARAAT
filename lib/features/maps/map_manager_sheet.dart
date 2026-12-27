import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/app_state.dart';
import '../../core/maps/map_download_service.dart';
import '../../core/models/routing_models.dart';
import '../../core/utils/formatters.dart';

Future<void> showMapManagerSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => const _MapManagerSheet(),
  );
}

class _MapManagerSheet extends StatefulWidget {
  const _MapManagerSheet();

  @override
  State<_MapManagerSheet> createState() => _MapManagerSheetState();
}

class _MapManagerSheetState extends State<_MapManagerSheet> {
  final MapDownloadService _service = MapDownloadService();
  final TextEditingController _urlController = TextEditingController();

  DownloadedMapStatus _localStatus = const DownloadedMapStatus(exists: false);
  MapReleaseManifest? _remoteManifest;
  bool _checking = false;
  bool _downloading = false;
  double _downloadProgress = 0;
  int _receivedBytes = 0;
  int _totalBytes = 0;
  String? _message;
  bool _isError = false;
  bool _initialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      _urlController.text = ParaatScope.of(context).mapManifestUrl;
      unawaited(_loadLocalStatus());
      _initialized = true;
    }
  }

  Future<void> _loadLocalStatus() async {
    final status = await _service.getLocalStatus();
    if (!mounted) return;
    setState(() => _localStatus = status);
  }

  @override
  void dispose() {
    _service.dispose();
    _urlController.dispose();
    super.dispose();
  }

  Future<void> _checkUpdates() async {
    final appState = ParaatScope.of(context);
    final url = _urlController.text.trim();
    await appState.setMapManifestUrl(url);

    setState(() {
      _checking = true;
      _message = null;
      _isError = false;
    });

    try {
      final manifest = await _service.fetchManifest(url);
      if (!mounted) return;
      final isUpToDate =
          _localStatus.exists &&
          appState.downloadedMapVersion == manifest.version;
      setState(() {
        _remoteManifest = manifest;
        _message = isUpToDate
            ? 'Je hebt al de nieuwste offline kaart van Nederland (versie ${manifest.version}).'
            : 'Nieuwe Nederland-kaart beschikbaar: versie ${manifest.version} (${manifest.sizeLabel}).';
        _isError = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _message = '$e';
        _isError = true;
      });
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  Future<void> _startDownload() async {
    final manifest = _remoteManifest;
    if (manifest == null) return;
    final appState = ParaatScope.of(context);

    setState(() {
      _downloading = true;
      _downloadProgress = 0;
      _receivedBytes = 0;
      _totalBytes = manifest.sizeBytes;
      _message =
          'Bezig met downloaden van Nederland-kaart (${manifest.sizeLabel})...';
      _isError = false;
    });

    try {
      final status = await _service.downloadMap(
        manifest,
        onProgress: (progress, received, total) {
          if (!mounted) return;
          setState(() {
            _downloadProgress = progress;
            _receivedBytes = received;
            _totalBytes = total;
          });
        },
      );
      await appState.setDownloadedMapVersion(manifest.version);
      var placesNote = '';
      if (manifest.placesUrl.isNotEmpty) {
        try {
          final count = await _service.downloadPlaces(manifest.placesUrl);
          await appState.reloadPlacesFromLocal();
          placesNote = ' + $count actuele noodlocaties';
        } catch (_) {
          // Kaart zelf is al succesvol bijgewerkt.
        }
      }
      if (!mounted) return;
      setState(() {
        _localStatus = status;
        _message =
            'Offline kaart van Nederland (versie ${manifest.version}, ${status.sizeLabel}$placesNote) is direct actief!';
        _isError = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _message = 'Download mislukt: $e';
        _isError = true;
      });
    } finally {
      if (mounted) setState(() => _downloading = false);
    }
  }

  Future<void> _downloadPlacesOnly() async {
    final manifest = _remoteManifest;
    if (manifest == null || manifest.placesUrl.isEmpty) return;
    final appState = ParaatScope.of(context);

    setState(() {
      _downloading = true;
      _downloadProgress = 0;
      _message = 'Actuele Nederlandse noodlocaties ophalen...';
      _isError = false;
    });

    try {
      final count = await _service.downloadPlaces(manifest.placesUrl);
      await appState.reloadPlacesFromLocal();
      if (!mounted) return;
      setState(() {
        _message =
            '$count actuele Nederlandse noodlocaties (AED’s, apotheken, ziekenhuizen, politie, brandweer) zijn bijgewerkt!';
        _isError = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _message = 'Bijwerken noodlocaties mislukt: $e';
        _isError = true;
      });
    } finally {
      if (mounted) setState(() => _downloading = false);
    }
  }

  Future<void> _removeDownloadedMap() async {
    final appState = ParaatScope.of(context);
    await _service.deleteDownloadedMap();
    await appState.setDownloadedMapVersion(null);
    await _loadLocalStatus();
    if (!mounted) return;
    setState(() {
      _message = 'Gedownloade kaart verwijderd. De ingebouwde basis-overzichtskaart van Nederland is weer actief.';
      _isError = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final appState = ParaatScope.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          4,
          20,
          MediaQuery.viewInsetsOf(context).bottom + 24,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.download_for_offline_rounded,
                    color: scheme.primary,
                    size: 28,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Offline Kaart Nederland (GitHub Releases)',
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Huidige status
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            _localStatus.exists
                                ? Icons.verified_rounded
                                : Icons.map_rounded,
                            color: _localStatus.exists
                                ? Colors.greenAccent
                                : scheme.primary,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              _localStatus.exists
                                  ? 'Gedownloade Nederland-kaart actief'
                                  : 'Ingebouwde basis-overzichtskaart (zoom 6–9)',
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        _localStatus.exists
                            ? 'Versie: ${appState.downloadedMapVersion ?? 'lokaal'} • Grootte: ${_localStatus.sizeLabel}'
                            : 'Download een uitgebreider PMTiles-kaartpakket van Nederland vanaf jouw GitHub Release voor meer offline detail.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      if (_localStatus.exists) ...[
                        const SizedBox(height: 8),
                        TextButton.icon(
                          onPressed: _downloading ? null : _removeDownloadedMap,
                          icon: const Icon(
                            Icons.delete_outline_rounded,
                            size: 18,
                          ),
                          label: const Text('Gedownloade kaart verwijderen'),
                        ),
                      ],
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 14),

              // GitHub Releases Manifest URL
              TextField(
                controller: _urlController,
                enabled: !_downloading,
                decoration: const InputDecoration(
                  labelText: 'GitHub Releases maps_manifest.json URL',
                  hintText: 'https://github.com/<gebruiker>/<repo>/releases/latest/download/maps_manifest.json',
                  prefixIcon: Icon(Icons.link_rounded),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: (_checking || _downloading) ? null : _checkUpdates,
                  icon: _checking
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.update_rounded),
                  label: const Text('Controleer op kaartupdate'),
                ),
              ),

              if (_remoteManifest != null) ...[
                const SizedBox(height: 14),
                Card(
                  color: scheme.surfaceContainerHigh,
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Release ${_remoteManifest!.version} (${_remoteManifest!.sizeLabel})',
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Zoom ${_remoteManifest!.minZoom}–${_remoteManifest!.maxZoom}'
                          '${_remoteManifest!.releasedAt.isNotEmpty ? ' • ${_remoteManifest!.releasedAt}' : ''}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                        if (_remoteManifest!.notes.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            _remoteManifest!.notes,
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                        const SizedBox(height: 12),
                        if (_downloading) ...[
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: LinearProgressIndicator(
                              minHeight: 10,
                              value: _downloadProgress > 0
                                  ? _downloadProgress
                                  : null,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            _totalBytes > 0
                                ? '${(_downloadProgress * 100).round()}% • ${formatMegabytes(_receivedBytes)} / ${formatMegabytes(_totalBytes)}'
                                : '${formatMegabytes(_receivedBytes)} gedownload...',
                            style: theme.textTheme.labelSmall,
                          ),
                        ] else ...[
                          SizedBox(
                            width: double.infinity,
                            child: FilledButton.icon(
                              onPressed: _service.supportsLocalDownload
                                  ? _startDownload
                                  : null,
                              icon: const Icon(Icons.download_rounded),
                              label: Text(
                                _service.supportsLocalDownload
                                    ? 'Download kaart + noodlocaties (${_remoteManifest!.sizeLabel})'
                                    : 'Alleen in native app (Android/iOS/Desktop)',
                              ),
                            ),
                          ),
                          if (_remoteManifest!.placesUrl.isNotEmpty &&
                              _service.supportsLocalDownload) ...[
                            const SizedBox(height: 8),
                            SizedBox(
                              width: double.infinity,
                              child: OutlinedButton.icon(
                                onPressed: _downloadPlacesOnly,
                                icon: const Icon(Icons.place_rounded),
                                label: Text(
                                  'Alleen noodlocaties bijwerken (${_remoteManifest!.placesSizeLabel})',
                                ),
                              ),
                            ),
                          ],
                        ],
                      ],
                    ),
                  ),
                ),
              ],

              if (_message != null) ...[
                const SizedBox(height: 12),
                Card(
                  color: _isError
                      ? scheme.errorContainer.withValues(alpha: 0.45)
                      : scheme.secondaryContainer,
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Text(
                      _message!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: _isError
                            ? scheme.onErrorContainer
                            : scheme.onSecondaryContainer,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
