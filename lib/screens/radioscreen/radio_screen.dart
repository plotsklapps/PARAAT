import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../data/nl_radio_stations.dart';
import '../../modals/radio_offline_info_modal.dart';
import '../../models/radio_station.dart';
import '../../state/emergency_radio_controller.dart';
import '../../state/ikredme_scope.dart';
import '../../utils/ui_helpers.dart';
import '../../widgets/ikredme_button_spinner.dart';
import '../../widgets/ikredme_home_action_button.dart';
import '../../widgets/ikredme_inline_loading_banner.dart';
import '../../widgets/ikredme_page_container.dart';
import 'widgets/fm_tuner_panel.dart';
import 'widgets/preset_station_card.dart';
import 'widgets/radio_favorites_section.dart';
import 'widgets/radio_offline_banner.dart';
import 'widgets/radio_regional_section.dart';

/// Volledige Noodradio-pagina met tastbare FM-tuner, directe publieke
/// noodzenders, favorieten-dropdown (max. 6) en regionale rampenzenders.
class RadioScreen extends StatefulWidget {
  const RadioScreen({super.key, this.embedded = true});

  /// Wanneer `true` wordt de pagina zonder eigen Scaffold/AppBar gerenderd
  /// zodat hij direct in de hoofd-TabBarView past.
  final bool embedded;

  @override
  State<RadioScreen> createState() => _RadioScreenState();
}

class _RadioScreenState extends State<RadioScreen> {
  bool _locatingRegion = false;
  bool _didAutoCheckGps = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_didAutoCheckGps) {
      _didAutoCheckGps = true;
      final appState = IkRedMeScope.of(context);
      if (!appState.location.hasLocation) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            unawaited(_detectRegionFromGps(requestPermission: false));
          }
        });
      }
    }
  }

  Future<void> _detectRegionFromGps({required bool requestPermission}) async {
    if (_locatingRegion) return;
    final appState = IkRedMeScope.read(context);
    if (requestPermission && mounted) setState(() => _locatingRegion = true);
    try {
      final err = await appState.location.refresh(
        requestPermission: requestPermission,
      );
      if (!mounted || !requestPermission) return;
      if (err != null) {
        showIkRedMeSnackBar(context, err);
      } else {
        final detected = appState.location.detectedRegion;
        if (detected != null) {
          showIkRedMeSnackBar(
            context,
            'Regio via GPS: ${detected.provinceName} (${detected.nearestCity}) → ${detected.station.name}',
          );
        }
      }
    } finally {
      if (mounted && _locatingRegion) setState(() => _locatingRegion = false);
    }
  }

  Future<void> _handleToggleFavorite(
    BuildContext context,
    EmergencyRadioController radio,
    EmergencyRadioStation station,
  ) async {
    final wasFavorite = radio.isFavorite(station.id);
    final ok = await radio.toggleFavorite(station);
    if (!context.mounted) return;
    if (!ok) {
      showIkRedMeSnackBar(
        context,
        'Maximaal ${IkRedMeRadioStations.maxFavorites} favorieten bereikt. '
        'Verwijder eerst een favoriet om ruimte te maken.',
      );
      return;
    }
    showIkRedMeSnackBar(
      context,
      wasFavorite
          ? '${station.name} verwijderd uit favorieten.'
          : '${station.name} opgeslagen in favorieten.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final appState = IkRedMeScope.of(context);
    final radio = appState.radio;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isOffline = appState.live.isOnline == false;

    // Standaardzender is altijd NPO Radio 1.
    radio.ensureDefaultStation(IkRedMeRadioStations.npoRadio1);

    final content = IkRedMePageContainer(
      child: ListenableBuilder(
        listenable: Listenable.merge([
          appState.location,
          appState.noodplan,
          radio,
        ]),
        builder: (context, _) {
          final current = radio.currentStation ?? IkRedMeRadioStations.npoRadio1;
          final favorites = radio.favoriteStations;
          final national = IkRedMeRadioStations.nationalStations;
          final regional = IkRedMeRadioStations.regionalStations;
          final activeRegional = appState.effectiveRegionalRadioStations;
          final activeRegionLabel = appState.effectiveRadioRegionLabel;
          final activeGps = appState.location.detectedRegion;

          void playStation(EmergencyRadioStation s) =>
              unawaited(radio.playStation(s, isOffline: isOffline));
          void toggleFav(EmergencyRadioStation s) =>
              unawaited(_handleToggleFavorite(context, radio, s));

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
            children: [
              RadioOfflineBanner(isOffline: isOffline),
              const SizedBox(height: 12),

              FmTunerPanel(
                station: current,
                frequencyMhz: radio.tunedFrequencyMhz,
                status: radio.status,
                isFavorite: radio.isFavorite(current.id),
                isOffline: isOffline,
                onPreviewFrequency: radio.previewFrequency,
                onCommitFrequency: (mhz) => unawaited(
                  radio.tuneToNearestFrequency(mhz, isOffline: isOffline),
                ),
                onScanStep: (delta) =>
                    unawaited(radio.scanStep(delta, isOffline: isOffline)),
                onTogglePlayPause: () =>
                    unawaited(radio.togglePlayPause(isOffline: isOffline)),
                onStop: () => unawaited(radio.stop()),
                onToggleFavorite: () => toggleFav(current),
              ),

              if (radio.isConnecting) ...[
                const SizedBox(height: 10),
                IkRedMeInlineLoadingBanner(
                  message: 'Verbinden met ${current.name}...',
                ),
              ] else if (radio.errorMessage != null) ...[
                const SizedBox(height: 10),
                Card(
                  color: scheme.errorContainer.withValues(alpha: 0.45),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Text(
                      radio.errorMessage!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onErrorContainer,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],

              // Volumeregelaar
              const SizedBox(height: 10),
              Card(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 6,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        radio.volume <= 0.01
                            ? Icons.volume_off_rounded
                            : Icons.volume_up_rounded,
                        size: 20,
                      ),
                      Expanded(
                        child: Slider(
                          value: radio.volume,
                          onChanged: (v) => unawaited(radio.setVolume(v)),
                        ),
                      ),
                      Text(
                        '${(radio.volume * 100).round()}%',
                        style: theme.textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Directe noodzenders (NPO Radio 1 standaard + actuele regionale rampenzender)
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Directe noodzenders',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          'Landelijk & $activeRegionLabel',
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  ActionChip(
                    avatar: _locatingRegion
                        ? const IkRedMeButtonSpinner(size: 14)
                        : Icon(
                            activeGps != null
                                ? Icons.my_location_rounded
                                : Icons.location_searching_rounded,
                            size: 16,
                          ),
                    label: Text(
                      _locatingRegion
                          ? 'GPS...'
                          : (activeGps != null ? 'GPS actief' : 'GPS-regio'),
                    ),
                    onPressed: _locatingRegion
                        ? null
                        : () => unawaited(
                            _detectRegionFromGps(requestPermission: true),
                          ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  PresetStationCard(
                    station: IkRedMeRadioStations.npoRadio1,
                    badge: 'Standaard • Landelijk',
                    isSelected: current.id == IkRedMeRadioStations.npoRadio1.id,
                    isPlaying:
                        current.id == IkRedMeRadioStations.npoRadio1.id &&
                        radio.isPlaying,
                    isConnecting:
                        current.id == IkRedMeRadioStations.npoRadio1.id &&
                        radio.isConnecting,
                    isFavorite: radio.isFavorite(
                      IkRedMeRadioStations.npoRadio1.id,
                    ),
                    highlightPrimary: true,
                    onTap: () => playStation(IkRedMeRadioStations.npoRadio1),
                    onToggleFavorite: () =>
                        toggleFav(IkRedMeRadioStations.npoRadio1),
                  ),
                  for (final s in activeRegional)
                    PresetStationCard(
                      station: s,
                      badge: activeGps != null
                          ? 'GPS • ${activeGps.provinceName}'
                          : 'Jouw regio • ${s.region}',
                      isSelected: current.id == s.id,
                      isPlaying: current.id == s.id && radio.isPlaying,
                      isConnecting: current.id == s.id && radio.isConnecting,
                      isFavorite: radio.isFavorite(s.id),
                      highlightPrimary: true,
                      onTap: () => playStation(s),
                      onToggleFavorite: () => toggleFav(s),
                    ),
                ],
              ),

              // Overige vooraf geladen publieke NL-zenders (geen commerciële zenders)
              const SizedBox(height: 18),
              Text(
                'Overige Nederlandse publieke zenders',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final s in national.skip(1))
                    PresetStationCard(
                      station: s,
                      badge: s.frequencyBadge,
                      isSelected: current.id == s.id,
                      isPlaying: current.id == s.id && radio.isPlaying,
                      isConnecting: current.id == s.id && radio.isConnecting,
                      isFavorite: radio.isFavorite(s.id),
                      highlightPrimary: false,
                      onTap: () => playStation(s),
                      onToggleFavorite: () => toggleFav(s),
                    ),
                ],
              ),

              const SizedBox(height: 20),
              RadioFavoritesSection(
                favorites: favorites,
                currentStation: current,
                onPlayStation: playStation,
                onToggleFavorite: toggleFav,
              ),

              const SizedBox(height: 20),
              RadioRegionalSection(
                nationalLead: national.first,
                regionalStations: regional,
                currentStation: current,
                isFavorite: radio.isFavorite,
                onPlayStation: playStation,
                onToggleFavorite: toggleFav,
              ),
            ],
          );
        },
      ),
    );

    if (widget.embedded) return content;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Noodradio'),
        actions: [
          IconButton(
            tooltip: 'Belangrijk: offline radio & noodpakket',
            onPressed: () => showRadioOfflineInfoModal(context),
            icon: const Icon(Icons.info_outline_rounded),
          ),
          const IkRedMeHomeActionButton(),
          const SizedBox(width: 4),
        ],
      ),
      body: content,
    );
  }
}
