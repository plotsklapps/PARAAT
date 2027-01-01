import 'package:material_ui/material_ui.dart';

import '../../../models/routing_models.dart';

class DistanceEstimateCard extends StatelessWidget {
  const DistanceEstimateCard({
    super.key,
    required this.estimate,
    required this.onOpenCompass,
    required this.onOpenSteps,
    required this.onOpenExternalNav,
    required this.onClose,
  });

  final IkRedMeDistanceEstimate estimate;
  final VoidCallback onOpenCompass;
  final VoidCallback onOpenSteps;
  final VoidCallback onOpenExternalNav;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final hasSteps = estimate.steps.isNotEmpty;

    return Card(
      elevation: 6,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: scheme.primary.withValues(alpha: 0.16),
                  foregroundColor: scheme.primary,
                  child: Icon(estimate.mode.icon),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        estimate.isOfflineFallback
                            ? '~${estimate.durationLabel}  •  ${estimate.directDistanceLabel} (${estimate.compassDirection})'
                            : '${estimate.durationLabel}  •  ${estimate.estimatedRoadDistanceLabel}',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        estimate.isOfflineFallback
                            ? '${estimate.fromLabel} → ${estimate.toLabel} • '
                                  'Offline schatting (ca. ${estimate.estimatedRoadDistanceLabel} over de weg)'
                            : '${estimate.fromLabel} → ${estimate.toLabel} • '
                                  '${estimate.mode.label}-route',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Sluiten',
                  onPressed: onClose,
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: onOpenCompass,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 42),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      textStyle: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    icon: const Icon(Icons.explore_rounded, size: 18),
                    label: const Text('Noodkompas'),
                  ),
                ),
                if (hasSteps) ...[
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    onPressed: onOpenSteps,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 42),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                    ),
                    icon: const Icon(
                      Icons.format_list_numbered_rounded,
                      size: 18,
                    ),
                    label: Text('Stappen (${estimate.steps.length})'),
                  ),
                ],
                const SizedBox(width: 6),
                IconButton.outlined(
                  tooltip: 'Open in eigen navigatie-app (online)',
                  onPressed: onOpenExternalNav,
                  icon: const Icon(Icons.open_in_new_rounded, size: 19),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
