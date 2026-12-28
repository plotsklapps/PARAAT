import 'package:material_ui/material_ui.dart';

import '../../../utils/formatters.dart';

class MeasureDistanceCard extends StatelessWidget {
  const MeasureDistanceCard({
    super.key,
    required this.pointCount,
    required this.totalMeters,
    required this.onClear,
  });

  final int pointCount;
  final double totalMeters;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Card(
      elevation: 4,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            Icon(Icons.straighten_rounded, color: scheme.primary),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    pointCount < 2
                        ? 'Tik op 2 of meer punten op de kaart'
                        : 'Gemeten afstand: ${formatDistanceMeters(totalMeters)}',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    'Hemelsbreed over $pointCount punt(en)',
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            if (pointCount > 0)
              TextButton(onPressed: onClear, child: const Text('Wis')),
          ],
        ),
      ),
    );
  }
}
