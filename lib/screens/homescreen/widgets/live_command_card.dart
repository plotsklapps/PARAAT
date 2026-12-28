import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../constants/app_constants.dart';
import '../../../data/nl_radio_stations.dart';
import '../../../modals/knmi_alerts_modal.dart';
import '../../../modals/nl_alerts_modal.dart';
import '../../../modals/update_center_modal/update_center_modal.dart';
import '../../../models/knmi_alert.dart';
import '../../../state/paraat_app_state.dart';
import '../../../utils/formatters.dart';
import '../../../utils/ui_helpers.dart';
import '../../../widgets/online_status_badge.dart';
import 'system_check_tile.dart';

/// Kritische Live Starttegel (Commandocentrum) op het startscherm van PARAAT.
class LiveCommandCard extends StatelessWidget {
  const LiveCommandCard({
    super.key,
    required this.appState,
    required this.guideCount,
  });

  final ParaatAppState appState;
  final int guideCount;

  IconData _iconForAlertLevel(KnmiAlertLevel level) {
    return switch (level) {
      KnmiAlertLevel.green => Icons.check_circle_rounded,
      KnmiAlertLevel.yellow => Icons.warning_amber_rounded,
      KnmiAlertLevel.orange => Icons.warning_amber_rounded,
      KnmiAlertLevel.red => Icons.crisis_alert_rounded,
    };
  }

  Future<void> _testInternet(BuildContext context) async {
    await appState.live.refresh();
    await appState.updates.checkInBackground();
    if (!context.mounted) return;
    if (appState.live.isOnline == true) {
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
    final err = await appState.location.refresh();
    if (!context.mounted) return;
    if (err != null) {
      showParaatSnackBar(context, err);
    } else {
      final region = appState.location.detectedRegion;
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
    final isOffline = appState.live.isOnline == false;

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
    final live = appState.live;
    final location = appState.location;
    final updates = appState.updates;

    return ListenableBuilder(
      listenable: radio,
      builder: (context, _) {
        final province = appState.selectedProvinceInfo;
        final activeNlAlerts = live.activeNlAlerts;
        final nearNlAlerts = appState.activeNlAlertsNearUser;
        final recentNlAlerts = live.recentNlAlerts;
        final provinceKnmi = appState.alertsForSelectedProvince;
        final allKnmi = live.snapshot.knmiAlerts;
        final recentKnmi = live.recentKnmiAlerts;
        final newsCount = live.snapshot.govNews.length;

        final hasActiveNlAlert = activeNlAlerts.isNotEmpty;
        final primaryNlAlert = nearNlAlerts.isNotEmpty
            ? nearNlAlerts.first
            : (hasActiveNlAlert ? activeNlAlerts.first : null);

        final highestKnmi = provinceKnmi.isNotEmpty
            ? provinceKnmi.first.level
            : live.snapshot.highestLevel;

        final accentColor = hasActiveNlAlert
            ? scheme.error
            : knmiAlertColor(highestKnmi, scheme);
        final onAccentColor = hasActiveNlAlert
            ? scheme.onError
            : knmiAlertOnColor(highestKnmi, scheme);

        final isOnline = live.isOnline;
        final gpsRegion = location.detectedRegion;
        final isRadio1Active =
            radio.currentStation?.id == ParaatRadioStations.npoRadio1.id;
        final isRadio1Playing = isRadio1Active && radio.isPlaying;
        final isRadio1Connecting = isRadio1Active && radio.isConnecting;
        final radioHasError = isRadio1Active && radio.errorMessage != null;

        final syncText = live.snapshot.lastSyncedAt == null
            ? 'Nog niet gesynchroniseerd'
            : 'Bijgewerkt om ${formatHourMinute(live.snapshot.lastSyncedAt)}';

        final issues = <String>[
          if (isOnline == false) 'Internet: geen verbinding — offline gidsen, noodplan en kaart blijven beschikbaar.',
          if (location.error != null) 'GPS: ${location.error!}',
          if (radioHasError) 'NPO Radio 1: ${radio.errorMessage!}',
        ];

        return Card(
          color: accentColor.withValues(alpha: hasActiveNlAlert ? 0.2 : 0.12),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Chip(
                        key: const Key('live_status_alert_chip'),
                        visualDensity: VisualDensity.compact,
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        color: WidgetStatePropertyAll(accentColor),
                        side: BorderSide(color: accentColor),
                        avatar: Icon(
                          hasActiveNlAlert
                              ? Icons.campaign_rounded
                              : _iconForAlertLevel(highestKnmi),
                          size: 16,
                          color: onAccentColor,
                        ),
                        label: SizedBox(
                          width: double.infinity,
                          child: Text(
                            hasActiveNlAlert
                                ? (nearNlAlerts.isNotEmpty
                                      ? 'NL-ALERT IN JOUW REGIO'
                                      : 'NL-ALERT ACTIEF')
                                : 'KNMI ${highestKnmi.label.toUpperCase()}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: onAccentColor,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OnlineStatusBadge(
                        key: const Key('live_status_online_chip'),
                        expand: true,
                        isOnline: isOnline,
                        isLoading: live.isRefreshing,
                        label: live.isRefreshing
                            ? 'Controleren...'
                            : (isOnline == false
                                  ? 'Offline modus'
                                  : (isOnline == true
                                        ? 'Online • Live'
                                        : 'Verbinden...')),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 12),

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
                          appState.navigation.openNlAlertOnMap(primaryNlAlert),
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
                              .replaceAll(RegExp(r'\s+'), ' ')
                              .trim()
                        : (allKnmi.isNotEmpty
                              ? 'In ${province.name} geldt geen waarschuwing. '
                                    'Tik op KNMI Alerts voor ${allKnmi.length} actieve melding(en).'
                              : 'Alle $guideCount Nederlandse noodgidsen, jouw noodplan en de offline kaart staan lokaal klaar op dit toestel.'),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium,
                  ),
                ],

                const SizedBox(height: 14),

                Row(
                  children: [
                    Expanded(
                      child: SystemCheckTile(
                        title: 'Internet',
                        statusText: live.isRefreshing
                            ? 'Testen...'
                            : (isOnline == true
                                  ? 'Online'
                                  : (isOnline == false ? 'Offline' : 'Testen')),
                        state: live.isRefreshing
                            ? CheckTileState.loading
                            : (isOnline == true
                                  ? CheckTileState.ok
                                  : (isOnline == false
                                        ? CheckTileState.error
                                        : CheckTileState.neutral)),
                        leadingIcon: isOnline == false
                            ? Icons.wifi_off_rounded
                            : Icons.wifi_rounded,
                        tooltip: 'Test internetverbinding & haal meldingen op',
                        onTap: live.isRefreshing
                            ? null
                            : () => unawaited(_testInternet(context)),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: SystemCheckTile(
                        title: 'GPS',
                        statusText: location.isRefreshing
                            ? 'Zoeken...'
                            : (gpsRegion != null
                                  ? gpsRegion.nearestCity
                                  : (location.error != null
                                        ? 'Geen fix'
                                        : 'Ververs')),
                        state: location.isRefreshing
                            ? CheckTileState.loading
                            : (gpsRegion != null
                                  ? CheckTileState.ok
                                  : (location.error != null
                                        ? CheckTileState.error
                                        : CheckTileState.warning)),
                        leadingIcon: Icons.my_location_rounded,
                        tooltip: 'Ververs GPS-locatie en noodregio',
                        onTap: location.isRefreshing
                            ? null
                            : () => unawaited(_refreshGps(context)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: SystemCheckTile(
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
                            ? CheckTileState.loading
                            : (isOnline == false || radioHasError
                                  ? CheckTileState.error
                                  : (isOnline == true
                                        ? CheckTileState.ok
                                        : CheckTileState.neutral)),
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
                    const SizedBox(width: 8),
                    Expanded(
                      child: SystemCheckTile(
                        title: 'NOS Nieuws',
                        statusText: live.isRefreshing
                            ? 'Laden...'
                            : (newsCount > 0
                                  ? (newsCount == 1
                                        ? '1 bericht'
                                        : '$newsCount berichten')
                                  : (isOnline == false
                                        ? 'Geen cache'
                                        : 'Geen nieuws')),
                        state: live.isRefreshing
                            ? CheckTileState.loading
                            : (newsCount > 0
                                  ? CheckTileState.ok
                                  : (isOnline == false
                                        ? CheckTileState.error
                                        : CheckTileState.neutral)),
                        leadingIcon: Icons.newspaper_rounded,
                        tooltip: 'Open NOS Nieuws (laatste 20 berichten)',
                        onTap: () => appState.navigation.selectTab(
                          ParaatTab.nieuws.index,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: SystemCheckTile(
                        title: 'NL-Alerts',
                        statusText: live.isRefreshing
                            ? 'Laden...'
                            : (hasActiveNlAlert
                                  ? '${activeNlAlerts.length} actief'
                                  : (recentNlAlerts.isNotEmpty
                                        ? '${recentNlAlerts.length} recent'
                                        : 'Geen actief')),
                        state: live.isRefreshing
                            ? CheckTileState.loading
                            : (hasActiveNlAlert
                                  ? CheckTileState.error
                                  : (isOnline == true ||
                                            recentNlAlerts.isNotEmpty
                                        ? CheckTileState.ok
                                        : CheckTileState.neutral)),
                        leadingIcon: Icons.campaign_rounded,
                        tooltip: 'Bekijk laatste 20 NL-Alerts',
                        onTap: () => showRecentNlAlertsModal(
                          context,
                          appState: appState,
                          alerts: recentNlAlerts,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: SystemCheckTile(
                        title: 'KNMI Alerts',
                        statusText: live.isRefreshing
                            ? 'Laden...'
                            : (allKnmi.isNotEmpty
                                  ? '${allKnmi.length} actief'
                                  : (recentKnmi.isNotEmpty
                                        ? '${recentKnmi.length} recent'
                                        : 'Code Groen')),
                        state: live.isRefreshing
                            ? CheckTileState.loading
                            : (highestKnmi == KnmiAlertLevel.red
                                  ? CheckTileState.error
                                  : (highestKnmi == KnmiAlertLevel.orange ||
                                            highestKnmi == KnmiAlertLevel.yellow
                                        ? CheckTileState.warning
                                        : (isOnline == true ||
                                                  recentKnmi.isNotEmpty
                                              ? CheckTileState.ok
                                              : CheckTileState.neutral))),
                        leadingIcon: Icons.thunderstorm_rounded,
                        tooltip: 'Bekijk actieve & laatste 20 KNMI-alerts',
                        onTap: () =>
                            showKnmiAlertsModal(context, appState: appState),
                      ),
                    ),
                  ],
                ),

                if (issues.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Card.filled(
                    margin: EdgeInsets.zero,
                    color: scheme.errorContainer,
                    child: Padding(
                      padding: const EdgeInsets.all(10),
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
                            if (i < issues.length - 1)
                              const SizedBox(height: 4),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],

                if (updates.hasPendingUpdates) ...[
                  const SizedBox(height: 10),
                  Card.filled(
                    margin: EdgeInsets.zero,
                    clipBehavior: Clip.antiAlias,
                    color: scheme.secondaryContainer,
                    child: ListTile(
                      dense: true,
                      onTap: () => showParaatUpdateCenterSheet(context),
                      leading: Icon(
                        Icons.system_update_alt_rounded,
                        size: 20,
                        color: scheme.onSecondaryContainer,
                      ),
                      title: Text(
                        updates.pendingUpdatesCount > 1
                            ? '${updates.pendingUpdatesCount} updates staan klaar'
                            : 'Update staat klaar',
                        style: theme.textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: scheme.onSecondaryContainer,
                        ),
                      ),
                      subtitle: updates.pendingUpdatesSummary != null
                          ? Text(
                              'Bijwerken: ${updates.pendingUpdatesSummary}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: scheme.onSecondaryContainer,
                              ),
                            )
                          : null,
                      trailing: Icon(
                        Icons.chevron_right_rounded,
                        color: scheme.onSecondaryContainer,
                      ),
                    ),
                  ),
                ],

                const SizedBox(height: 10),
                Text(
                  live.isRefreshing
                      ? 'NL-Alert, KNMI & NOS nieuws ophalen...'
                      : 'NL-Alert, KNMI & NOS • $syncText',
                  style: theme.textTheme.labelSmall,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
