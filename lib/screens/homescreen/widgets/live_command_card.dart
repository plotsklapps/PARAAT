import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../constants/app_constants.dart';
import '../../../data/nl_radio_stations.dart';
import '../../../modals/knmi_alerts_modal.dart';
import '../../../modals/nl_alerts_modal.dart';
import '../../../modals/update_center_modal/update_center_modal.dart';
import '../../../state/ikredme_app_state.dart';
import '../../../utils/formatters.dart';
import '../../../utils/ui_helpers.dart';
import 'live_status_header.dart';
import 'live_system_checks_grid.dart';

/// Kritische Live Starttegel (Commandocentrum) op het startscherm van IkRedMe.
class LiveCommandCard extends StatelessWidget {
  const LiveCommandCard({
    super.key,
    required this.appState,
    required this.guideCount,
  });

  final IkRedMeAppState appState;
  final int guideCount;

  Future<void> _testInternet(BuildContext context) async {
    await appState.live.refresh();
    await appState.updates.checkInBackground();
    if (!context.mounted) return;
    if (appState.live.isOnline == true) {
      showIkRedMeSnackBar(
        context,
        'Internet werkt • NL-Alert, KNMI en nieuws zijn bijgewerkt.',
      );
    } else {
      showIkRedMeSnackBar(
        context,
        'Geen internetverbinding. Offline noodgidsen en kaart blijven beschikbaar.',
      );
    }
  }

  Future<void> _refreshGps(BuildContext context) async {
    final err = await appState.location.refresh();
    if (!context.mounted) return;
    if (err != null) {
      showIkRedMeSnackBar(context, err);
    } else {
      final region = appState.location.detectedRegion;
      if (region != null) {
        showIkRedMeSnackBar(
          context,
          'GPS werkt • ${region.nearestCity} (${region.provinceName})',
        );
      }
    }
  }

  Future<void> _toggleNpoRadio1(BuildContext context) async {
    final radio = appState.radio;
    final radio1 = IkRedMeRadioStations.npoRadio1;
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

        final hasActiveNlAlert = activeNlAlerts.isNotEmpty;
        final primaryNlAlert = nearNlAlerts.isNotEmpty
            ? nearNlAlerts.first
            : (hasActiveNlAlert ? activeNlAlerts.first : null);

        final highestKnmi = provinceKnmi.isNotEmpty
            ? provinceKnmi.first.level
            : live.snapshot.highestLevel;

        final accentColor = hasActiveNlAlert
            ? scheme.error
            : highestKnmi.colorFor(scheme);
        final onAccentColor = hasActiveNlAlert
            ? scheme.onError
            : highestKnmi.onColorFor(scheme);

        final isOnline = live.isOnline;
        final isRadio1Active =
            radio.currentStation?.id == IkRedMeRadioStations.npoRadio1.id;
        final isRadio1Playing = isRadio1Active && radio.isPlaying;
        final isRadio1Connecting = isRadio1Active && radio.isConnecting;
        final radioHasError = isRadio1Active && radio.errorMessage != null;

        final syncText = live.snapshot.lastSyncedAt == null
            ? 'Nog niet gesynchroniseerd'
            : 'Bijgewerkt om ${formatHourMinute(live.snapshot.lastSyncedAt)}';

        final issues = <String>[
          if (isOnline == false)
            'Internet: geen verbinding — offline gidsen, noodplan en kaart blijven beschikbaar.',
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
                LiveStatusHeader(
                  hasActiveNlAlert: hasActiveNlAlert,
                  hasNearNlAlert: nearNlAlerts.isNotEmpty,
                  primaryNlAlert: primaryNlAlert,
                  highestKnmi: highestKnmi,
                  provinceName: province.name,
                  provinceKnmi: provinceKnmi,
                  allKnmi: allKnmi,
                  guideCount: guideCount,
                  accentColor: accentColor,
                  onAccentColor: onAccentColor,
                  isOnline: isOnline,
                  isRefreshing: live.isRefreshing,
                  onOpenNlAlertOnMap: appState.navigation.openNlAlertOnMap,
                ),
                const SizedBox(height: 14),
                LiveSystemChecksGrid(
                  isOnline: isOnline,
                  isLiveRefreshing: live.isRefreshing,
                  isLocationRefreshing: location.isRefreshing,
                  gpsCityLabel: location.detectedRegion?.nearestCity,
                  locationError: location.error,
                  isRadio1Connecting: isRadio1Connecting,
                  isRadio1Playing: isRadio1Playing,
                  radioHasError: radioHasError,
                  newsCount: live.snapshot.govNews.length,
                  activeNlCount: activeNlAlerts.length,
                  recentNlCount: recentNlAlerts.length,
                  activeKnmiCount: allKnmi.length,
                  recentKnmiCount: recentKnmi.length,
                  highestKnmi: highestKnmi,
                  onTestInternet: () => unawaited(_testInternet(context)),
                  onRefreshGps: () => unawaited(_refreshGps(context)),
                  onToggleRadio1: () => unawaited(_toggleNpoRadio1(context)),
                  onOpenNews: () =>
                      appState.navigation.selectTab(IkRedMeTab.nieuws.index),
                  onOpenNlAlerts: () => showRecentNlAlertsModal(
                    context,
                    appState: appState,
                    alerts: recentNlAlerts,
                  ),
                  onOpenKnmiAlerts: () =>
                      showKnmiAlertsModal(context, appState: appState),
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
                      onTap: () => showIkRedMeUpdateCenterSheet(context),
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
