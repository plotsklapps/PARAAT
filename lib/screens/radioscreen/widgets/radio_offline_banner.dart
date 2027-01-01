import 'package:material_ui/material_ui.dart';

import '../../../modals/radio_offline_info_modal.dart';

/// Toont bovenaan het Noodradio-scherm een opvallende waarschuwing wanneer
/// internet ontbreekt, of een compacte tip over een losse FM-noodradio online.
class RadioOfflineBanner extends StatelessWidget {
  const RadioOfflineBanner({super.key, required this.isOffline});

  final bool isOffline;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    if (isOffline) {
      return InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => showRadioOfflineInfoModal(context),
        child: Card(
          color: scheme.errorContainer.withValues(alpha: 0.55),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.wifi_off_rounded, color: scheme.onErrorContainer),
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
      );
    }

    return Tooltip(
      message: 'Belangrijk: offline radio & noodpakket',
      child: Card.outlined(
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          dense: true,
          onTap: () => showRadioOfflineInfoModal(context),
          leading: Icon(Icons.info_outline_rounded, color: scheme.primary),
          title: Text(
            'Live luisteren vereist internet. Zonder internet is een losse FM-noodradio nodig.',
            style: theme.textTheme.bodySmall,
          ),
          trailing: const Icon(Icons.chevron_right_rounded, size: 18),
        ),
      ),
    );
  }
}
