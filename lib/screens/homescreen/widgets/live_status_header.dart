import 'package:material_ui/material_ui.dart';

import '../../../models/knmi_alert.dart';
import '../../../models/nl_alert.dart';
import '../../../widgets/online_status_badge.dart';

/// Bovenste gedeelte van de LiveCommandCard: KNMI/NL-Alert status-chip,
/// online-indicator, hoofdtitel, samenvatting en optionele kaartknop.
class LiveStatusHeader extends StatelessWidget {
  const LiveStatusHeader({
    super.key,
    required this.hasActiveNlAlert,
    required this.hasNearNlAlert,
    required this.primaryNlAlert,
    required this.highestKnmi,
    required this.provinceName,
    required this.provinceKnmi,
    required this.allKnmi,
    required this.guideCount,
    required this.accentColor,
    required this.onAccentColor,
    required this.isOnline,
    required this.isRefreshing,
    required this.onOpenNlAlertOnMap,
  });

  final bool hasActiveNlAlert;
  final bool hasNearNlAlert;
  final NlAlertItem? primaryNlAlert;
  final KnmiAlertLevel highestKnmi;
  final String provinceName;
  final List<KnmiWeatherAlert> provinceKnmi;
  final List<KnmiWeatherAlert> allKnmi;
  final int guideCount;
  final Color accentColor;
  final Color onAccentColor;
  final bool? isOnline;
  final bool isRefreshing;
  final ValueChanged<NlAlertItem> onOpenNlAlertOnMap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Column(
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
                      : highestKnmi.icon,
                  size: 16,
                  color: onAccentColor,
                ),
                label: SizedBox(
                  width: double.infinity,
                  child: Text(
                    hasActiveNlAlert
                        ? (hasNearNlAlert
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
                isLoading: isRefreshing,
                label: isRefreshing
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
            hasNearNlAlert
                ? 'Actief NL-Alert in jouw omgeving'
                : 'Actief NL-Alert in Nederland',
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w900,
              height: 1.2,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            primaryNlAlert!.dutchMessage,
            maxLines: 4,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w600,
              height: 1.35,
            ),
          ),
          if (primaryNlAlert!.polygon.isNotEmpty) ...[
            const SizedBox(height: 10),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: scheme.error,
                foregroundColor: scheme.onError,
              ),
              onPressed: () => onOpenNlAlertOnMap(primaryNlAlert!),
              icon: const Icon(Icons.map_rounded, size: 18),
              label: const Text('Bekijk gevarengebied op kaart'),
            ),
          ],
        ] else ...[
          Text(
            provinceKnmi.isEmpty && allKnmi.isEmpty
                ? 'Geen actieve NL-Alerts of KNMI-waarschuwingen'
                : (provinceKnmi.isNotEmpty
                      ? '${provinceKnmi.first.title} ($provinceName)'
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
                      ? 'In $provinceName geldt geen waarschuwing. '
                            'Tik op KNMI Alerts voor ${allKnmi.length} actieve melding(en).'
                      : 'Alle $guideCount Nederlandse noodgidsen, jouw noodplan en de offline kaart staan lokaal klaar op dit toestel.'),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodyMedium,
          ),
        ],
      ],
    );
  }
}
