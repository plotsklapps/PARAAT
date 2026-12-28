import 'package:material_ui/material_ui.dart';

import '../../../modals/stick_settings_modal.dart';

class DisclaimerCard extends StatelessWidget {
  const DisclaimerCard({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        onTap: () => showStickSettingsSheet(context),
        leading: const Icon(Icons.info_outline_rounded, size: 20),
        title: Text(
          'Onafhankelijke app (geen officiële overheidsapp). '
          'Gebaseerd op openbare informatie van Rijksoverheid.nl, '
          'Denk vooruit en KNMI (CC0 1.0). Tik voor bronvermelding & disclaimer.',
          style: theme.textTheme.bodySmall,
        ),
      ),
    );
  }
}
