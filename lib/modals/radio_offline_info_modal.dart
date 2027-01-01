import 'package:material_ui/material_ui.dart';

import 'ikredme_bottom_sheet.dart';

Future<void> showRadioOfflineInfoModal(BuildContext context) {
  return showIkRedMeModalBottomSheet<void>(
    context: context,
    builder: (sheetCtx) {
      final theme = Theme.of(sheetCtx);
      final scheme = theme.colorScheme;
      return IkRedMeBottomSheetFrame(
        icon: Icons.radio_rounded,
        title: 'Over Noodradio & offline luisteren',
        subtitle: 'Belangrijk bij stroom- en internetuitval',
        body: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Card.filled(
              color: scheme.errorContainer,
              child: ListTile(
                leading: Icon(
                  Icons.wifi_off_rounded,
                  color: scheme.onErrorContainer,
                ),
                title: Text(
                  'Zonder internet kan een smartphone géén live radio '
                  'afspelen. Moderne telefoons hebben geen ingebouwde '
                  'FM- of DAB+-ontvanger.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: scheme.onErrorContainer,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Advies voor je noodpakket',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Schaf een losse (standalone) FM-noodradio op batterijen of met '
              'opwindmechanisme/zonnepaneel aan. Valt het internet uit, dan '
              'vind je in dit scherm altijd offline de juiste FM-frequentie '
              'voor jouw provincie en stad.',
              style: theme.textTheme.bodyMedium?.copyWith(height: 1.45),
            ),
            const SizedBox(height: 12),
            Text(
              'Zolang er wel internet is, luister je hier direct naar de '
              'officiële Nederlandse publieke zenders en regionale '
              'rampenzenders — zonder commerciële reclame.',
              style: theme.textTheme.bodySmall?.copyWith(height: 1.45),
            ),
          ],
        ),
      );
    },
  );
}
