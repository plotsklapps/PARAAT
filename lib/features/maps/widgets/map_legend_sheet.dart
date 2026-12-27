import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/models/paraat_models.dart';
import '../../../core/utils/external_launcher.dart';

Future<void> showMapLegendSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheetCtx) {
      final theme = Theme.of(sheetCtx);
      final scheme = theme.colorScheme;
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Kaartlegenda & Bronnen (Nederland)',
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 14),
                for (final kind in EmergencyPoiKind.values)
                  _LegendRow(color: kind.color, label: kind.legendLabel),
                const _LegendRow(
                  color: Color(0xFF1565C0),
                  label: 'Berekende route over wegen/fietspaden (online)',
                ),
                const _LegendRow(
                  color: Color(0xFFD84315),
                  label: 'Directe koers & afstand (offline schatting)',
                ),
                const SizedBox(height: 14),
                Text(
                  'Online gebruikt PARAAT de officiële Kadaster BRT-Achtergrondkaart en '
                  'PDOK Locatieserver (CC-BY 4.0) en OpenRouteService (HeiGIT) voor routeberekening. '
                  'Zonder internet schakelt de app automatisch over naar de lokale offline kaart en directe schatting.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ActionChip(
                      avatar: const Icon(Icons.public_rounded, size: 16),
                      label: const Text('© Kadaster / PDOK (CC-BY 4.0)'),
                      onPressed: () => launchExternalUrl(
                        sheetCtx,
                        ParaatConstants.pdokCopyrightUrl,
                      ),
                    ),
                    ActionChip(
                      avatar: const Icon(Icons.route_rounded, size: 16),
                      label: const Text('openrouteservice.org (HeiGIT)'),
                      onPressed: () => launchExternalUrl(
                        sheetCtx,
                        ParaatConstants.orsCopyrightUrl,
                      ),
                    ),
                    ActionChip(
                      avatar: const Icon(Icons.map_outlined, size: 16),
                      label: const Text('© OpenStreetMap-bijdragers (ODbL)'),
                      onPressed: () => launchExternalUrl(
                        sheetCtx,
                        ParaatConstants.osmCopyrightUrl,
                      ),
                    ),
                  ],
                ),
              ],
            ),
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
