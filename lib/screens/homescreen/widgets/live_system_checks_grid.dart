import 'package:material_ui/material_ui.dart';

import '../../../models/knmi_alert.dart';
import 'system_check_tile.dart';

/// 3×2 systeemcheck-raster in de LiveCommandCard: Internet, GPS, NPO Radio 1,
/// NOS Nieuws, NL-Alerts en KNMI Alerts.
class LiveSystemChecksGrid extends StatelessWidget {
  const LiveSystemChecksGrid({
    super.key,
    required this.isOnline,
    required this.isLiveRefreshing,
    required this.isLocationRefreshing,
    required this.gpsCityLabel,
    required this.locationError,
    required this.isRadio1Connecting,
    required this.isRadio1Playing,
    required this.radioHasError,
    required this.newsCount,
    required this.activeNlCount,
    required this.recentNlCount,
    required this.activeKnmiCount,
    required this.recentKnmiCount,
    required this.highestKnmi,
    required this.onTestInternet,
    required this.onRefreshGps,
    required this.onToggleRadio1,
    required this.onOpenNews,
    required this.onOpenNlAlerts,
    required this.onOpenKnmiAlerts,
  });

  final bool? isOnline;
  final bool isLiveRefreshing;
  final bool isLocationRefreshing;
  final String? gpsCityLabel;
  final String? locationError;
  final bool isRadio1Connecting;
  final bool isRadio1Playing;
  final bool radioHasError;
  final int newsCount;
  final int activeNlCount;
  final int recentNlCount;
  final int activeKnmiCount;
  final int recentKnmiCount;
  final KnmiAlertLevel highestKnmi;
  final VoidCallback onTestInternet;
  final VoidCallback onRefreshGps;
  final VoidCallback onToggleRadio1;
  final VoidCallback onOpenNews;
  final VoidCallback onOpenNlAlerts;
  final VoidCallback onOpenKnmiAlerts;

  @override
  Widget build(BuildContext context) {
    final hasActiveNlAlert = activeNlCount > 0;

    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: SystemCheckTile(
                title: 'Internet',
                statusText: isLiveRefreshing
                    ? 'Testen...'
                    : (isOnline == true
                          ? 'Online'
                          : (isOnline == false ? 'Offline' : 'Testen')),
                state: isLiveRefreshing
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
                onTap: isLiveRefreshing ? null : onTestInternet,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: SystemCheckTile(
                title: 'GPS',
                statusText: isLocationRefreshing
                    ? 'Zoeken...'
                    : (gpsCityLabel ??
                          (locationError != null ? 'Geen fix' : 'Ververs')),
                state: isLocationRefreshing
                    ? CheckTileState.loading
                    : (gpsCityLabel != null
                          ? CheckTileState.ok
                          : (locationError != null
                                ? CheckTileState.error
                                : CheckTileState.warning)),
                leadingIcon: Icons.my_location_rounded,
                tooltip: 'Ververs GPS-locatie en noodregio',
                onTap: isLocationRefreshing ? null : onRefreshGps,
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
                                : (isOnline == true ? 'Online' : 'Testen'))),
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
                onTap: isRadio1Connecting ? null : onToggleRadio1,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: SystemCheckTile(
                title: 'NOS Nieuws',
                statusText: isLiveRefreshing
                    ? 'Laden...'
                    : (newsCount > 0
                          ? (newsCount == 1
                                ? '1 bericht'
                                : '$newsCount berichten')
                          : (isOnline == false ? 'Geen cache' : 'Geen nieuws')),
                state: isLiveRefreshing
                    ? CheckTileState.loading
                    : (newsCount > 0
                          ? CheckTileState.ok
                          : (isOnline == false
                                ? CheckTileState.error
                                : CheckTileState.neutral)),
                leadingIcon: Icons.newspaper_rounded,
                tooltip: 'Open NOS Nieuws (laatste 20 berichten)',
                onTap: onOpenNews,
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
                statusText: isLiveRefreshing
                    ? 'Laden...'
                    : (hasActiveNlAlert
                          ? '$activeNlCount actief'
                          : (recentNlCount > 0
                                ? '$recentNlCount recent'
                                : 'Geen actief')),
                state: isLiveRefreshing
                    ? CheckTileState.loading
                    : (hasActiveNlAlert
                          ? CheckTileState.error
                          : (isOnline == true || recentNlCount > 0
                                ? CheckTileState.ok
                                : CheckTileState.neutral)),
                leadingIcon: Icons.campaign_rounded,
                tooltip: 'Bekijk laatste 20 NL-Alerts',
                onTap: onOpenNlAlerts,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: SystemCheckTile(
                title: 'KNMI Alerts',
                statusText: isLiveRefreshing
                    ? 'Laden...'
                    : (activeKnmiCount > 0
                          ? '$activeKnmiCount actief'
                          : (recentKnmiCount > 0
                                ? '$recentKnmiCount recent'
                                : 'Code Groen')),
                state: isLiveRefreshing
                    ? CheckTileState.loading
                    : (highestKnmi == KnmiAlertLevel.red
                          ? CheckTileState.error
                          : (highestKnmi == KnmiAlertLevel.orange ||
                                    highestKnmi == KnmiAlertLevel.yellow
                                ? CheckTileState.warning
                                : (isOnline == true || recentKnmiCount > 0
                                      ? CheckTileState.ok
                                      : CheckTileState.neutral))),
                leadingIcon: Icons.thunderstorm_rounded,
                tooltip: 'Bekijk actieve & laatste 20 KNMI-alerts',
                onTap: onOpenKnmiAlerts,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
