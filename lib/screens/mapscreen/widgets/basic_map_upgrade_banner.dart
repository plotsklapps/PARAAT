import 'package:material_ui/material_ui.dart';

class BasicMapUpgradeBanner extends StatelessWidget {
  const BasicMapUpgradeBanner({
    super.key,
    required this.onDownload,
    required this.onDismiss,
  });

  final VoidCallback onDownload;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Card(
      elevation: 4,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
        child: Row(
          children: [
            Icon(Icons.download_for_offline_rounded, color: scheme.primary),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Compacte offline basiskaart actief. Download het volledige offline Nederland-kaartpakket voor meer detail zonder internet.',
                style: theme.textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: 6),
            FilledButton(
              onPressed: onDownload,
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 36),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                textStyle: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              child: const Text('Download'),
            ),
            IconButton(
              tooltip: 'Sluiten',
              visualDensity: VisualDensity.compact,
              onPressed: onDismiss,
              icon: const Icon(Icons.close_rounded, size: 18),
            ),
          ],
        ),
      ),
    );
  }
}
