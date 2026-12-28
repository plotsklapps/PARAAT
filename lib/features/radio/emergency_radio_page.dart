import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../app/app_state.dart';
import '../../../core/data/nl_radio_stations.dart';
import '../../../core/services/emergency_radio_controller.dart';
import '../../../core/widgets/paraat_bottom_sheet.dart';
import '../../../core/widgets/paraat_common_widgets.dart';
import 'widgets/fm_tuner_dial.dart';

/// Volledige Noodradio-pagina met tastbare FM-tuner, directe publieke
/// noodzenders, favorieten-dropdown (max. 6) en regionale rampenzenders.
class EmergencyRadioPage extends StatefulWidget {
  const EmergencyRadioPage({super.key, this.embedded = true});

  /// Wanneer `true` wordt de pagina zonder eigen Scaffold/AppBar gerenderd
  /// zodat hij direct in de hoofd-TabBarView past.
  final bool embedded;

  @override
  State<EmergencyRadioPage> createState() => _EmergencyRadioPageState();
}

class _EmergencyRadioPageState extends State<EmergencyRadioPage> {
  bool _locatingRegion = false;
  bool _didAutoCheckGps = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_didAutoCheckGps) {
      _didAutoCheckGps = true;
      final appState = ParaatScope.of(context);
      if (!appState.hasGpsLocation) {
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
    final appState = ParaatScope.of(context);
    if (requestPermission && mounted) setState(() => _locatingRegion = true);
    try {
      final err = await appState.refreshGpsLocation(
        requestPermission: requestPermission,
      );
      if (!mounted || !requestPermission) return;
      if (err != null) {
        showParaatSnackBar(context, err);
      } else {
        final detected = appState.detectedGpsRegion;
        if (detected != null) {
          showParaatSnackBar(
            context,
            'Regio via GPS: ${detected.provinceName} (${detected.nearestCity}) → ${detected.station.name}',
          );
        }
      }
    } finally {
      if (mounted && _locatingRegion) setState(() => _locatingRegion = false);
    }
  }

  Future<void> _showOfflineRadioInfoSheet(BuildContext context) {
    return showParaatModalBottomSheet<void>(
      context: context,
      builder: (sheetCtx) {
        final theme = Theme.of(sheetCtx);
        final scheme = theme.colorScheme;
        return ParaatBottomSheetFrame(
          icon: Icons.radio_rounded,
          title: 'Over Noodradio & offline luisteren',
          subtitle: 'Belangrijk bij stroom- en internetuitval',
          body: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Card(
                color: scheme.errorContainer.withValues(alpha: 0.45),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.wifi_off_rounded,
                        color: scheme.onErrorContainer,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Zonder internet kan een smartphone géén live radio '
                          'afspelen. Moderne telefoons hebben geen ingebouwde '
                          'FM- of DAB+-ontvanger.',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: scheme.onErrorContainer,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Advies voor je noodpakket',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Schaf een losse (standalone) FM-noodradio op batterijen of met '
                'opwindmechanisme/zonnepaneel aan. Valt het internet uit, dan '
                'vind je in dit scherm altijd offline de juiste FM-frequentie '
                'voor jouw provincie en stad.',
                style: theme.textTheme.bodyMedium?.copyWith(height: 1.45),
              ),
              const SizedBox(height: 12),
              Text(
                'Zolang er wel internet is, luister je hier direct naar de '
                'officiële Nederlandse publieke zenders en regionale '
                'rampenzenders — zonder commerciële reclame.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  height: 1.45,
                ),
              ),
            ],
          ),
        );
      },
    );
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
      showParaatSnackBar(
        context,
        'Maximaal ${ParaatRadioStations.maxFavorites} favorieten bereikt. '
        'Verwijder eerst een favoriet om ruimte te maken.',
      );
      return;
    }
    showParaatSnackBar(
      context,
      wasFavorite
          ? '${station.name} verwijderd uit favorieten.'
          : '${station.name} opgeslagen in favorieten.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final appState = ParaatScope.of(context);
    final radio = appState.radio;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isOffline = appState.isOnline == false;

    // Standaardzender is altijd NPO Radio 1.
    radio.ensureDefaultStation(ParaatRadioStations.npoRadio1);

    final content = ParaatPageContainer(
      child: ListenableBuilder(
        listenable: Listenable.merge([appState, radio]),
        builder: (context, _) {
          final current = radio.currentStation ?? ParaatRadioStations.npoRadio1;
          final favorites = radio.favoriteStations;
          final national = ParaatRadioStations.nationalStations;
          final regional = ParaatRadioStations.regionalStations;
          final activeRegional = appState.effectiveRegionalRadioStations;
          final activeRegionLabel = appState.effectiveRadioRegionLabel;
          final activeGps = appState.detectedGpsRegion;

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
            children: [
              // Wanneer offline: altijd prominent tonen. Online: subtiel + info-icoon.
              if (isOffline) ...[
                InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => _showOfflineRadioInfoSheet(context),
                  child: Card(
                    color: scheme.errorContainer.withValues(alpha: 0.55),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.wifi_off_rounded,
                            color: scheme.onErrorContainer,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Geen internet — live radio niet beschikbaar',
                                  style: theme.textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w800,
                                    color: scheme.onErrorContainer,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Zonder internet kan een telefoon geen radio afspelen. '
                                  'Gebruik een losse (standalone) FM-noodradio en stem af '
                                  'op de frequenties hieronder.',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: scheme.onErrorContainer,
                                    height: 1.4,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Icon(
                            Icons.info_outline_rounded,
                            size: 18,
                            color: scheme.onErrorContainer,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ] else ...[
                Tooltip(
                  message: 'Belangrijk: offline radio & noodpakket',
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => _showOfflineRadioInfoSheet(context),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: scheme.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: scheme.outlineVariant),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.info_outline_rounded,
                            size: 18,
                            color: scheme.primary,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Live luisteren vereist internet. Zonder internet is een losse FM-noodradio nodig.',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                          Icon(
                            Icons.chevron_right_rounded,
                            size: 18,
                            color: scheme.onSurfaceVariant,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ],

              // Radio tuner met FM-schaal, zelfdraaiknop & scan-knoppen
              FmTunerPanel(
                station: current,
                frequencyMhz: radio.tunedFrequencyMhz,
                status: radio.status,
                isFavorite: radio.isFavorite(current.id),
                isOffline: isOffline,
                onPreviewFrequency: radio.previewFrequency,
                onCommitFrequency: (mhz) {
                  unawaited(
                    radio.tuneToNearestFrequency(mhz, isOffline: isOffline),
                  );
                },
                onScanStep: (delta) {
                  unawaited(radio.scanStep(delta, isOffline: isOffline));
                },
                onTogglePlayPause: () {
                  unawaited(radio.togglePlayPause(isOffline: isOffline));
                },
                onStop: () {
                  unawaited(radio.stop());
                },
                onToggleFavorite: () {
                  unawaited(_handleToggleFavorite(context, radio, current));
                },
              ),

              if (radio.isConnecting) ...[
                const SizedBox(height: 10),
                ParaatInlineLoadingBanner(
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
                        color: scheme.onSurfaceVariant,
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
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  ActionChip(
                    avatar: _locatingRegion
                        ? const ParaatButtonSpinner(size: 14)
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
                  _PresetStationCard(
                    station: ParaatRadioStations.npoRadio1,
                    badge: 'Standaard • Landelijk',
                    isSelected: current.id == ParaatRadioStations.npoRadio1.id,
                    isPlaying:
                        current.id == ParaatRadioStations.npoRadio1.id &&
                        radio.isPlaying,
                    isConnecting:
                        current.id == ParaatRadioStations.npoRadio1.id &&
                        radio.isConnecting,
                    isFavorite: radio.isFavorite(
                      ParaatRadioStations.npoRadio1.id,
                    ),
                    highlightPrimary: true,
                    onTap: () => unawaited(
                      radio.playStation(
                        ParaatRadioStations.npoRadio1,
                        isOffline: isOffline,
                      ),
                    ),
                    onToggleFavorite: () => unawaited(
                      _handleToggleFavorite(
                        context,
                        radio,
                        ParaatRadioStations.npoRadio1,
                      ),
                    ),
                  ),
                  for (final s in activeRegional)
                    _PresetStationCard(
                      station: s,
                      badge: activeGps != null
                          ? 'GPS • ${activeGps.provinceName}'
                          : 'Jouw regio • ${s.region}',
                      isSelected: current.id == s.id,
                      isPlaying: current.id == s.id && radio.isPlaying,
                      isConnecting: current.id == s.id && radio.isConnecting,
                      isFavorite: radio.isFavorite(s.id),
                      highlightPrimary: true,
                      onTap: () =>
                          unawaited(radio.playStation(s, isOffline: isOffline)),
                      onToggleFavorite: () =>
                          unawaited(_handleToggleFavorite(context, radio, s)),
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
                    _PresetStationCard(
                      station: s,
                      badge: s.frequencyBadge,
                      isSelected: current.id == s.id,
                      isPlaying: current.id == s.id && radio.isPlaying,
                      isConnecting: current.id == s.id && radio.isConnecting,
                      isFavorite: radio.isFavorite(s.id),
                      highlightPrimary: false,
                      onTap: () =>
                          unawaited(radio.playStation(s, isOffline: isOffline)),
                      onToggleFavorite: () =>
                          unawaited(_handleToggleFavorite(context, radio, s)),
                    ),
                ],
              ),

              // Dropdown: Favorieten (max. 6)
              const SizedBox(height: 20),
              Text(
                'Favorieten (${favorites.length}/${ParaatRadioStations.maxFavorites})',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              if (favorites.isEmpty)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        Icon(
                          Icons.star_outline_rounded,
                          color: scheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Nog geen favorieten opgeslagen. Tik op de ster bij '
                            'een zender om maximaal ${ParaatRadioStations.maxFavorites} '
                            'zenders snel bereikbaar te houden.',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              else ...[
                DropdownButtonFormField<String>(
                  key: ValueKey('fav_${favorites.map((e) => e.id).join('_')}'),
                  initialValue: favorites.any((f) => f.id == current.id)
                      ? current.id
                      : null,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Kies uit je favoriete zenders',
                    prefixIcon: Icon(Icons.star_rounded),
                  ),
                  hint: const Text('Selecteer een favoriete zender'),
                  items: [
                    for (final fav in favorites)
                      DropdownMenuItem(
                        value: fav.id,
                        child: Text(
                          '${fav.name} • ${fav.frequencyBadge}',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (id) {
                    if (id == null) return;
                    final target = ParaatRadioStations.byId(id);
                    if (target != null) {
                      unawaited(
                        radio.playStation(target, isOffline: isOffline),
                      );
                    }
                  },
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final fav in favorites)
                      InputChip(
                        avatar: const Icon(Icons.star_rounded, size: 16),
                        label: Text(fav.shortName),
                        selected: current.id == fav.id,
                        onPressed: () => unawaited(
                          radio.playStation(fav, isOffline: isOffline),
                        ),
                        onDeleted: () => unawaited(
                          _handleToggleFavorite(context, radio, fav),
                        ),
                        deleteButtonTooltipMessage: 'Verwijder uit favorieten',
                      ),
                  ],
                ),
              ],

              // Dropdown: Overige regionale rampenzenders (alle 13 officiële)
              const SizedBox(height: 20),
              Text(
                'Alle regionale rampenzenders (per provincie)',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                key: ValueKey('reg_${current.id}'),
                initialValue: regional.any((r) => r.id == current.id)
                    ? current.id
                    : null,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Kies een regionale rampenzender',
                  prefixIcon: Icon(Icons.cell_tower_rounded),
                ),
                hint: const Text('Selecteer provincie / regionale omroep'),
                items: [
                  for (final r in regional)
                    DropdownMenuItem(
                      value: r.id,
                      child: Text(
                        '${r.region} — ${r.name} (${r.frequencyBadge})',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (id) {
                  if (id == null) return;
                  final target = ParaatRadioStations.byId(id);
                  if (target != null) {
                    unawaited(radio.playStation(target, isOffline: isOffline));
                  }
                },
              ),

              // Compact offline frequentieoverzicht per provincie & stad
              const SizedBox(height: 20),
              Card(
                child: ExpansionTile(
                  leading: const Icon(Icons.list_alt_rounded),
                  title: const Text(
                    'Offline FM-frequentielijst (per provincie & stad)',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: const Text(
                    'Altijd zonder internet beschikbaar voor je losse FM-noodradio',
                  ),
                  children: [
                    for (final s in [national.first, ...regional])
                      ListTile(
                        dense: true,
                        leading: Icon(
                          current.id == s.id
                              ? Icons.graphic_eq_rounded
                              : Icons.radio_rounded,
                          color: current.id == s.id
                              ? scheme.primary
                              : scheme.onSurfaceVariant,
                        ),
                        title: Text(
                          '${s.name} (${s.region})',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text('${s.fmSummary}\n${s.cities}'),
                        isThreeLine: true,
                        trailing: IconButton(
                          tooltip: radio.isFavorite(s.id)
                              ? 'Verwijderen uit favorieten'
                              : 'Toevoegen aan favorieten',
                          onPressed: () => unawaited(
                            _handleToggleFavorite(context, radio, s),
                          ),
                          icon: Icon(
                            radio.isFavorite(s.id)
                                ? Icons.star_rounded
                                : Icons.star_outline_rounded,
                            color: radio.isFavorite(s.id)
                                ? scheme.secondary
                                : scheme.onSurfaceVariant,
                          ),
                        ),
                        onTap: () => unawaited(
                          radio.playStation(s, isOffline: isOffline),
                        ),
                      ),
                  ],
                ),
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
            onPressed: () => _showOfflineRadioInfoSheet(context),
            icon: const Icon(Icons.info_outline_rounded),
          ),
          const ParaatHomeActionButton(),
          const SizedBox(width: 4),
        ],
      ),
      body: content,
    );
  }
}

class _PresetStationCard extends StatelessWidget {
  const _PresetStationCard({
    required this.station,
    required this.badge,
    required this.isSelected,
    required this.isPlaying,
    required this.isConnecting,
    required this.isFavorite,
    required this.highlightPrimary,
    required this.onTap,
    required this.onToggleFavorite,
  });

  final EmergencyRadioStation station;
  final String badge;
  final bool isSelected;
  final bool isPlaying;
  final bool isConnecting;
  final bool isFavorite;
  final bool highlightPrimary;
  final VoidCallback onTap;
  final VoidCallback onToggleFavorite;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final bgColor = isSelected
        ? scheme.primaryContainer
        : (highlightPrimary
              ? scheme.secondaryContainer.withValues(alpha: 0.65)
              : scheme.surfaceContainerLow);
    final fgColor = isSelected ? scheme.onPrimaryContainer : scheme.onSurface;

    return ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 152, maxWidth: 220),
      child: Material(
        color: bgColor,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: isSelected ? scheme.primary : scheme.outlineVariant,
                width: isSelected ? 1.5 : 1,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (isConnecting)
                  ParaatButtonSpinner(size: 16, color: fgColor)
                else
                  Icon(
                    isPlaying
                        ? Icons.graphic_eq_rounded
                        : (highlightPrimary
                              ? Icons.cell_tower_rounded
                              : Icons.radio_rounded),
                    size: 18,
                    color: isSelected ? scheme.primary : fgColor,
                  ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        station.shortName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: fgColor,
                        ),
                      ),
                      Text(
                        badge,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: fgColor.withValues(alpha: 0.78),
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 28,
                    minHeight: 28,
                  ),
                  tooltip: isFavorite
                      ? 'Verwijderen uit favorieten'
                      : 'Opslaan in favorieten',
                  onPressed: onToggleFavorite,
                  icon: Icon(
                    isFavorite
                        ? Icons.star_rounded
                        : Icons.star_outline_rounded,
                    size: 18,
                    color: isFavorite
                        ? scheme.secondary
                        : fgColor.withValues(alpha: 0.65),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
