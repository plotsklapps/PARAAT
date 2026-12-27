import 'package:material_ui/material_ui.dart';

import '../../../core/models/paraat_models.dart';

Future<void> showMapLegendSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (context) {
      final theme = Theme.of(context);
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Kaartlegenda (Nederland)',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 14),
              for (final kind in EmergencyPoiKind.values)
                _LegendRow(color: kind.color, label: kind.legendLabel),
              const _LegendRow(
                color: Color(0xFF1565C0),
                label: 'Berekende of opgeslagen A→B route',
              ),
              const SizedBox(height: 12),
              Text(
                'Online gebruikt PARAAT OpenStreetMap tot straatniveau (© OpenStreetMap-bijdragers). '
                'Zonder internet schakelt de app automatisch over naar de lokale offline kaart van Nederland.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

class _LegendRow extends StatelessWidget {
  const _LegendRow({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Container(
            width: 18,
            height: 18,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(5),
              border: Border.all(color: Colors.white24),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(child: Text(label)),
        ],
      ),
    );
  }
}
