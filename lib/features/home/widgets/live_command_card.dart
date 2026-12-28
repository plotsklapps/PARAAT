import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../app/app_state.dart';
import '../../../core/data/nl_radio_stations.dart';
import '../../../core/services/live_gov_service.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/paraat_bottom_sheet.dart';
import '../../../core/widgets/paraat_common_widgets.dart';
import '../../updates/update_center_sheet.dart';

/// Kritische Live Starttegel (Commandocentrum) op het startscherm van PARAAT.
///
/// Toont direct bij appstart de belangrijkste actuele status op prioriteit:
/// 1. Actieve NL-Alerts (met knop naar het rode gevarengebied op de kaart)
/// 2. KNMI-weerwaarschuwingen (Code Groen / Geel / Oranje / Rood)
/// 3. 3-punts live check: Internet ✓, GPS ✓ en directe 1-tik NPO Radio 1 knop
/// 4. Duidelijke foutmeldingen bij problemen & klikbare melding voor updates.
class LiveCommandCard extends StatelessWidget {
  const LiveCommandCard({
    super.key,
    required this.appState,
    required this.guideCount,
  });

  final ParaatAppState appState;
  final int guideCount;

  Color _colorForAlertLevel(KnmiAlertLevel level, ColorScheme scheme) {
    return switch (level) {
      KnmiAlertLevel.green => paraatSuccessColor(scheme),
      KnmiAlertLevel.yellow => scheme.secondary,
      KnmiAlertLevel.orange => scheme.secondary,
      KnmiAlertLevel.red => scheme.error,
    };
  }

  Color _onColorForAlertLevel(KnmiAlertLevel level, ColorScheme scheme) {
    return switch (level) {
      KnmiAlertLevel.green => scheme.onPrimary,
      KnmiAlertLevel.yellow => scheme.onSecondary,
      KnmiAlertLevel.orange => scheme.onSecondary,
      KnmiAlertLevel.red => scheme.onError,
    };
  }

  Future<void> _showRecentNlAlertsSheet(
    BuildContext context,
    List<NlAlertItem> alerts,
  ) {
    return showParaatModalBottomSheet<void>(
      context: context,
      builder: (sheetCtx) {
        final theme = Theme.of(sheetCtx);
        final scheme = theme.colorScheme;
        final now = DateTime.now();
        return ParaatBottomSheetFrame(
          icon: Icons.campaign_rounded,
          title: 'Recente NL-Alerts in Nederland',
          subtitle: 'Aanvullend via internet • Officiële Cell Broadcast blijft leidend',
          body: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final alert in alerts.take(8)) ...[
                Builder(
                  builder: (_) {
                    final active = alert.isActiveAt(now);
                    return Card(
                      color: active
                          ? scheme.errorContainer.withValues(alpha: 0.5)
                          : scheme.surfaceContainerLow,
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: active
                                        ? scheme.error
                                        : scheme.surfaceContainerHighest,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    active ? 'ACTIEF' : 'RECENT',
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      fontWeight: FontWeight.w800,
                                      color: active
                                          ? scheme.onError
                                          : scheme.onSurfaceVariant,
                                      fontSize: 10,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                if (alert.startAt != null)
                                  Text(
                                    formatDutchDateTimeShort(alert.startAt),
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              alert.dutchMessage,
                              style: theme.textTheme.bodySmall?.copyWith(
                                height: 1.4,
                              ),
                            ),
                            if (alert.polygon.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Align(
                                alignment: Alignment.centerRight,
                                child: TextButton.icon(
                                  onPressed: () {
                                    Navigator.of(sheetCtx).pop();
                                    appState.openNlAlertOnMap(alert);
                                  },
                                  icon: const Icon(Icons.map_rounded, size: 16),
                                  label: const Text('Toon gebied op kaart'),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 8),
              ],
            ],
          ),
        );
      },
    );
  }

  Future<void> _testInternet(BuildContext context) async {
    await appState.refreshLiveData();
    await appState.checkUpdatesInBackground();
    if (!context.mounted) return;
    if (appState.isOnline == true) {
      showParaatSnackBar(
        context,
        'Internet werkt • NL-Alert, KNMI en nieuws zijn bijgewerkt.',
      );
    } else {
      showParaatSnackBar(
        context,
        'Geen internetverbinding. Offline noodgidsen en kaart blijven beschikbaar.',
      );
    }
  }

  Future<void> _refreshGps(BuildContext context) async {
    final err = await appState.refreshGpsLocation();
    if (!context.mounted) return;
    if (err != null) {
      showParaatSnackBar(context, err);
    } else {
      final region = appState.detectedGpsRegion;
      if (region != null) {
        showParaatSnackBar(
          context,
          'GPS werkt • ${region.nearestCity} (${region.provinceName})',
        );
      }
    }
  }

  Future<void> _toggleNpoRadio1(BuildContext context) async {
    final radio = appState.radio;
    final radio1 = ParaatRadioStations.npoRadio1;
    final isOffline = appState.isOnline == false;

    if (radio.currentStation?.id == radio1.id &&
        (radio.isPlaying || radio.isPaused)) {
      await radio.togglePlayPause(isOffline: isOffline);
      return;
    }
    await radio.playStation(radio1, isOffline: isOffline);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final radio = appState.radio;

    return ListenableBuilder(
      listenable: radio,
      builder: (context, _) {
        final province = appState.selectedProvinceInfo;
        final activeNlAlerts = appState.activeNlAlerts;
        final nearNlAlerts = appState.activeNlAlertsNearUser;
        final recentNlAlerts = appState.recentNlAlerts;
        final provinceKnmi = appState.alertsForSelectedProvince;
        final allKnmi = appState.liveSnapshot.knmiAlerts;

        final hasActiveNlAlert = activeNlAlerts.isNotEmpty;
        final primaryNlAlert = nearNlAlerts.isNotEmpty
            ? nearNlAlerts.first
            : (hasActiveNlAlert ? activeNlAlerts.first : null);

        final highestKnmi = provinceKnmi.isNotEmpty
            ? provinceKnmi.first.level
            : appState.liveSnapshot.highestLevel;

        final accentColor = hasActiveNlAlert
            ? scheme.error
            : _colorForAlertLevel(highestKnmi, scheme);
        final onAccentColor = hasActiveNlAlert
            ? scheme.onError
            : _onColorForAlertLevel(highestKnmi, scheme);

        final isOnline = appState.isOnline;
        final gpsRegion = appState.detectedGpsRegion;
        final isRadio1Active =
            radio.currentStation?.id == ParaatRadioStations.npoRadio1.id;
        final isRadio1Playing = isRadio1Active && radio.isPlaying;
        final isRadio1Connecting = isRadio1Active && radio.isConnecting;
        final radioHasError = isRadio1Active && radio.errorMessage != null;

        final syncText = appState.liveSnapshot.lastSyncedAt == null
            ? 'Nog niet gesynchroniseerd'
            : 'Bijgewerkt om ${formatHourMinute(appState.liveSnapshot.lastSyncedAt)}';

        // Verzamel actuele foutmeldingen voor een duidelijke diagnostiekbalk.
        final issues = <String>[
          if (isOnline == false) 'Internet: geen verbinding — offline gidsen, noodplan en kaart blijven beschikbaar.',
          if (appState.gpsError != null) 'GPS: ${appState.gpsError!}',
          if (radioHasError) 'NPO Radio 1: ${radio.errorMessage!}',
        ];

        return Card(
          color: accentColor.withValues(alpha: hasActiveNlAlert ? 0.2 : 0.12),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 1. Bovenste statusbadges (NL-Alert / KNMI + Online)
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: accentColor,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            hasActiveNlAlert
                                ? Icons.campaign_rounded
                                : Icons.thunderstorm_rounded,
                            size: 16,
                            color: onAccentColor,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            hasActiveNlAlert
                                ? (nearNlAlerts.isNotEmpty
                                      ? 'NL-ALERT IN JOUW REGIO'
                                      : 'NL-ALERT ACTIEF')
                                : 'KNMI ${highestKnmi.label.toUpperCase()}',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: onAccentColor,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    OnlineStatusBadge(
                      isOnline: isOnline,
                      isLoading: appState.isRefreshingLive,
                      label: appState.isRefreshingLive
                          ? 'Controleren...'
                          : (isOnline == false
                                ? 'Offline modus'
                                : (isOnline == true
                                      ? 'Online • Live'
                                      : 'Verbinden...')),
                    ),
                  ],
                ),

                const SizedBox(height: 12),

                // 2. Hoofdtitel & kritische melding
                if (primaryNlAlert != null) ...[
                  Text(
                    nearNlAlerts.isNotEmpty
                        ? 'Actief NL-Alert in jouw omgeving'
                        : 'Actief NL-Alert in Nederland',
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w900,
                      height: 1.2,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    primaryNlAlert.dutchMessage,
                    maxLines: 4,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                      height: 1.35,
                    ),
                  ),
                  if (primaryNlAlert.polygon.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: scheme.error,
                        foregroundColor: scheme.onError,
                      ),
                      onPressed: () =>
                          appState.openNlAlertOnMap(primaryNlAlert),
                      icon: const Icon(Icons.map_rounded, size: 18),
                      label: const Text('Bekijk gevarengebied op kaart'),
                    ),
                  ],
                ] else ...[
                  Text(
                    provinceKnmi.isEmpty && allKnmi.isEmpty
                        ? 'Geen actieve NL-Alerts of KNMI-waarschuwingen'
                        : (provinceKnmi.isNotEmpty
                              ? '${provinceKnmi.first.title} (${province.name})'
                              : 'Elders in Nederland: ${allKnmi.first.title}'),
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                      height: 1.25,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    provinceKnmi.isNotEmpty
                        ? provinceKnmi.first.summary
                        : (allKnmi.isNotEmpty
                              ? 'In ${province.name} geldt geen waarschuwing. '
                                    'Actief in ${allKnmi.length} gebied(en): '
                                    '${allKnmi.take(5).map((a) => a.area).join(', ')}'
                                    '${allKnmi.length > 5 ? ' e.a.' : ''}.'
                              : 'Alle $guideCount Nederlandse noodgidsen, jouw noodplan en de offline kaart staan lokaal klaar op dit toestel.'),
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],

                // KNMI regiochips indien actief
                if (allKnmi.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final alert in allKnmi.take(6))
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: _colorForAlertLevel(
                              alert.level,
                              scheme,
                            ).withValues(alpha: 0.22),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: _colorForAlertLevel(
                                alert.level,
                                scheme,
                              ).withValues(alpha: 0.55),
                            ),
                          ),
                          child: Text(
                            '${alert.area} • ${alert.level.label}',
                            style: theme.textTheme.labelSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],

                const SizedBox(height: 14),

                // 3. Systeemchecks & directe acties: Internet ✓ • GPS ✓ • NPO Radio 1 ▶
                Row(
                  children: [
                    Expanded(
                      child: _SystemCheckTile(
                        title: 'Internet',
                        statusText: appState.isRefreshingLive
                            ? 'Testen...'
                            : (isOnline == true
                                  ? 'Online'
                                  : (isOnline == false ? 'Offline' : 'Testen')),
                        state: appState.isRefreshingLive
                            ? _CheckTileState.loading
                            : (isOnline == true
                                  ? _CheckTileState.ok
                                  : (isOnline == false
                                        ? _CheckTileState.error
                                        : _CheckTileState.neutral)),
                        leadingIcon: isOnline == false
                            ? Icons.wifi_off_rounded
                            : Icons.wifi_rounded,
                        tooltip: 'Test internetverbinding & haal meldingen op',
                        onTap: appState.isRefreshingLive
                            ? null
                            : () => unawaited(_testInternet(context)),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _SystemCheckTile(
                        title: 'GPS',
                        statusText: appState.isRefreshingGps
                            ? 'Zoeken...'
                            : (gpsRegion != null
                                  ? gpsRegion.nearestCity
                                  : (appState.gpsError != null
                                        ? 'Niet actief'
                                        : 'Ververs')),
                        state: appState.isRefreshingGps
                            ? _CheckTileState.loading
                            : (gpsRegion != null
                                  ? _CheckTileState.ok
                                  : (appState.gpsError != null
                                        ? _CheckTileState.error
                                        : _CheckTileState.warning)),
                        leadingIcon: Icons.my_location_rounded,
                        tooltip: 'Ververs GPS-locatie en noodregio',
                        onTap: appState.isRefreshingGps
                            ? null
                            : () => unawaited(_refreshGps(context)),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _SystemCheckTile(
                        title: 'NPO Radio 1',
                        statusText: isRadio1Connecting
                            ? 'Laden...'
                            : (isOnline == false
                                  ? 'Offline'
                                  : (radioHasError
                                        ? 'Fout'
                                        : (isOnline == true
                                              ? 'Online'
                                              : 'Testen'))),
                        state: isRadio1Connecting
                            ? _CheckTileState.loading
                            : (isOnline == false || radioHasError
                                  ? _CheckTileState.error
                                  : (isOnline == true
                                        ? _CheckTileState.ok
                                        : _CheckTileState.neutral)),
                        leadingIcon: isRadio1Playing
                            ? Icons.pause_circle_filled_rounded
                            : Icons.play_circle_filled_rounded,
                        tooltip: isRadio1Playing
                            ? 'Pauzeer NPO Radio 1'
                            : 'Start direct NPO Radio 1',
                        onTap: isRadio1Connecting
                            ? null
                            : () => unawaited(_toggleNpoRadio1(context)),
                      ),
                    ),
                  ],
                ),

                // 4. Duidelijke foutmeldingen als Internet, GPS of Radio niet in orde is
                if (issues.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: scheme.errorContainer.withValues(alpha: 0.55),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: scheme.error.withValues(alpha: 0.45),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (var i = 0; i < issues.length; i++) ...[
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                Icons.error_outline_rounded,
                                size: 16,
                                color: scheme.onErrorContainer,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  issues[i],
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: scheme.onErrorContainer,
                                    fontWeight: FontWeight.w600,
                                    height: 1.35,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (i < issues.length - 1) const SizedBox(height: 4),
                        ],
                      ],
                    ),
                  ),
                ],

                // 5. Kwartaalupdate-melding wanneer er een update klaarstaat
                if (appState.hasPendingUpdates) ...[
                  const SizedBox(height: 10),
                  Material(
                    color: scheme.secondaryContainer.withValues(alpha: 0.85),
                    borderRadius: BorderRadius.circular(12),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => showParaatUpdateCenterSheet(context),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.system_update_alt_rounded,
                              size: 18,
                              color: scheme.onSecondaryContainer,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    appState.pendingUpdatesCount > 1
                                        ? '${appState.pendingUpdatesCount} updates staan klaar'
                                        : 'Update staat klaar',
                                    style: theme.textTheme.labelMedium
                                        ?.copyWith(
                                          fontWeight: FontWeight.w800,
                                          color: scheme.onSecondaryContainer,
                                        ),
                                  ),
                                  if (appState.pendingUpdatesSummary != null)
                                    Text(
                                      'Bijwerken: ${appState.pendingUpdatesSummary}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.labelSmall
                                          ?.copyWith(
                                            color: scheme.onSecondaryContainer
                                                .withValues(alpha: 0.85),
                                          ),
                                    ),
                                ],
                              ),
                            ),
                            Text(
                              'Bijwerken',
                              style: theme.textTheme.labelMedium?.copyWith(
                                fontWeight: FontWeight.w800,
                                color: scheme.primary,
                              ),
                            ),
                            const SizedBox(width: 2),
                            Icon(
                              Icons.chevron_right_rounded,
                              size: 18,
                              color: scheme.primary,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],

                // 6. Subtiele bronregel + recente NL-Alerts knop
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        appState.isRefreshingLive
                            ? 'NL-Alert, KNMI & nieuws ophalen...'
                            : 'NL-Alert & KNMI • $syncText',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                    if (recentNlAlerts.isNotEmpty)
                      InkWell(
                        borderRadius: BorderRadius.circular(8),
                        onTap: () =>
                            _showRecentNlAlertsSheet(context, recentNlAlerts),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 4,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'Recente NL-Alerts (${recentNlAlerts.length})',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: scheme.primary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Icon(
                                Icons.chevron_right_rounded,
                                size: 15,
                                color: scheme.primary,
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

enum _CheckTileState { ok, warning, error, loading, neutral }

class _SystemCheckTile extends StatelessWidget {
  const _SystemCheckTile({
    required this.title,
    required this.statusText,
    required this.state,
    required this.leadingIcon,
    required this.tooltip,
    required this.onTap,
  });

  final String title;
  final String statusText;
  final _CheckTileState state;
  final IconData leadingIcon;
  final String tooltip;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    final successColor = paraatSuccessColor(scheme);
    final Color badgeColor;
    final Widget badgeWidget;
    switch (state) {
      case _CheckTileState.ok:
        badgeColor = successColor;
        badgeWidget = Icon(
          Icons.check_circle_rounded,
          size: 16,
          color: successColor,
        );
      case _CheckTileState.warning:
        badgeColor = scheme.secondary;
        badgeWidget = Icon(
          Icons.warning_amber_rounded,
          size: 16,
          color: scheme.secondary,
        );
      case _CheckTileState.error:
        badgeColor = scheme.error;
        badgeWidget = Icon(Icons.error_rounded, size: 16, color: scheme.error);
      case _CheckTileState.loading:
        badgeColor = scheme.primary;
        badgeWidget = const ParaatButtonSpinner(size: 14);
      case _CheckTileState.neutral:
        badgeColor = scheme.outlineVariant;
        badgeWidget = Icon(
          Icons.radio_button_unchecked_rounded,
          size: 15,
          color: scheme.onSurfaceVariant,
        );
    }

    return Tooltip(
      message: tooltip,
      child: Material(
        color: scheme.surfaceContainerLow.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: state == _CheckTileState.neutral
                    ? scheme.outlineVariant
                    : badgeColor.withValues(alpha: 0.65),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Icon(
                      leadingIcon,
                      size: 16,
                      color: state == _CheckTileState.ok
                          ? successColor
                          : (state == _CheckTileState.error
                                ? scheme.error
                                : scheme.primary),
                    ),
                    const Spacer(),
                    badgeWidget,
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  statusText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: state == _CheckTileState.error
                        ? scheme.error
                        : scheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                    fontSize: 11,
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
