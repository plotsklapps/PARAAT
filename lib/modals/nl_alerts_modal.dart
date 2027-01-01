import 'package:material_ui/material_ui.dart';

import '../models/nl_alert.dart';
import '../state/ikredme_app_state.dart';
import '../utils/formatters.dart';
import 'ikredme_bottom_sheet.dart';

Future<void> showRecentNlAlertsModal(
  BuildContext context, {
  required IkRedMeAppState appState,
  required List<NlAlertItem> alerts,
}) {
  return showIkRedMeModalBottomSheet<void>(
    context: context,
    builder: (sheetCtx) {
      final theme = Theme.of(sheetCtx);
      final scheme = theme.colorScheme;
      final now = DateTime.now();
      return IkRedMeBottomSheetFrame(
        icon: Icons.campaign_rounded,
        title: 'Recente NL-Alerts in Nederland',
        subtitle:
            'Aanvullend via internet • Officiële Cell Broadcast blijft leidend',
        body: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (alerts.isEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Text(
                    'Geen recente NL-Alerts ontvangen. Controleer je internetverbinding of werk bij via Updates.',
                    style: theme.textTheme.bodySmall,
                  ),
                ),
              ),
            for (final alert in alerts.take(20)) ...[
              Builder(
                builder: (_) {
                  final active = alert.isActiveAt(now);
                  return Card(
                    color: active
                        ? scheme.errorContainer.withValues(alpha: 0.5)
                        : null,
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Chip(
                                visualDensity: VisualDensity.compact,
                                materialTapTargetSize:
                                    MaterialTapTargetSize.shrinkWrap,
                                color: active
                                    ? WidgetStatePropertyAll(scheme.error)
                                    : null,
                                label: Text(
                                  active ? 'ACTIEF' : 'RECENT',
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    fontWeight: FontWeight.w800,
                                    color: active ? scheme.onError : null,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              if (alert.startAt != null)
                                Text(
                                  formatDutchDateTimeShort(alert.startAt),
                                  style: theme.textTheme.labelSmall,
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
                                  appState.navigation.openNlAlertOnMap(alert);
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
