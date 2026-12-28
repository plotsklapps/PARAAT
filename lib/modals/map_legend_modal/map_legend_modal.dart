import 'package:material_ui/material_ui.dart';

import '../../constants/app_constants.dart';
import '../../models/paraat_place.dart';
import '../../utils/external_launcher.dart';
import '../paraat_bottom_sheet.dart';
import 'widgets/legend_row.dart';

Future<void> showMapLegendModal(BuildContext context) {
  return showParaatModalBottomSheet<void>(
    context: context,
    builder: (sheetCtx) {
      final theme = Theme.of(sheetCtx);
      final scheme = theme.colorScheme;
      return ParaatBottomSheetFrame(
        icon: Icons.layers_rounded,
        title: 'Kaartlegenda & Bronnen (Nederland)',
        body: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final kind in EmergencyPoiKind.values)
              LegendRow(color: kind.colorFor(scheme), label: kind.legendLabel),
            LegendRow(
              color: scheme.primary,
              label: 'Berekende route over wegen/fietspaden (online)',
            ),
            LegendRow(
              color: scheme.secondary,
              label: 'Directe koers & afstand (offline schatting)',
            ),
            const SizedBox(height: 14),
            Text(
              'Online gebruikt ${ParaatConstants.appName} de officiële Kadaster BRT-Achtergrondkaart en '
              'PDOK Locatieserver (CC-BY 4.0) en OpenRouteService (HeiGIT) voor routeberekening. '
              'Zonder internet schakelt de app automatisch over naar de lokale offline kaart en directe schatting.',
              style: theme.textTheme.bodySmall,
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
      );
    },
  );
}
