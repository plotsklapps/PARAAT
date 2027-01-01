import 'package:material_ui/material_ui.dart';

import '../../../constants/app_constants.dart';
import '../../../modals/stick_settings_modal.dart';
import '../../../modals/update_center_modal/update_center_modal.dart';
import '../../../state/ikredme_scope.dart';
import '../../../utils/ui_helpers.dart';
import '../../../widgets/online_status_badge.dart';
import '../../searchscreen/search_screen.dart';

/// Zijmenu (Drawer) linksboven in IkRedMe met alle verplaatste AppBar-acties,
/// thema-instelling, bronnen/disclaimer en tijdelijke placeholders.
class IkRedMeDrawer extends StatelessWidget {
  const IkRedMeDrawer({super.key});

  @override
  Widget build(BuildContext context) {
    final appState = IkRedMeScope.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = appState.theme.isDark;
    final isOnline = appState.live.isOnline;
    final updates = appState.updates;

    return Drawer(
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.symmetric(vertical: 8),
          children: [
            // Compacte Drawer-header
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 20,
                        backgroundColor: scheme.primary,
                        foregroundColor: scheme.onPrimary,
                        child: const Icon(Icons.shield_rounded, size: 22),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              IkRedMeConstants.appName,
                              style: theme.textTheme.titleLarge?.copyWith(
                                color: scheme.primary,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 0.8,
                              ),
                            ),
                            Text(
                              appState.effectiveRadioRegionLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  OnlineStatusBadge(
                    isOnline: isOnline,
                    isLoading: appState.live.isRefreshing,
                    label: appState.live.isRefreshing
                        ? 'Controleren...'
                        : (isOnline == false
                              ? 'Nederland • Offline modus'
                              : 'Nederland • Online'),
                  ),
                ],
              ),
            ),
            const Divider(),

            // Verplaatste AppBar-acties als ListTiles
            ListTile(
              leading: Badge(
                isLabelVisible: updates.hasPendingUpdates,
                smallSize: 8,
                child: const Icon(Icons.system_update_alt_rounded),
              ),
              title: const Text('Updates'),
              subtitle: Text(
                updates.hasPendingUpdates
                    ? (updates.pendingUpdatesSummary ??
                          '${updates.pendingUpdatesCount} update(s) beschikbaar')
                    : 'Kaart, noodlocaties, zenders, NL-Alert & nieuws',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              onTap: () {
                Navigator.of(context).pop();
                showIkRedMeUpdateCenterSheet(context);
              },
            ),
            ListTile(
              leading: const Icon(Icons.search_rounded),
              title: const Text('Zoeken'),
              subtitle: const Text('Gidsen, PDF’s, video’s & noodlocaties'),
              onTap: () {
                Navigator.of(context).pop();
                pushIkRedMePage<void>(context, const SearchScreen());
              },
            ),
            SwitchListTile(
              secondary: Icon(
                isDark ? Icons.dark_mode_rounded : Icons.light_mode_rounded,
              ),
              title: const Text('Donker thema'),
              subtitle: Text(
                isDark
                    ? 'Aan (batterijzuinig in nood)'
                    : 'Uit (hoog contrast in zonlicht)',
              ),
              value: isDark,
              onChanged: (_) => appState.theme.toggle(),
            ),
            ListTile(
              leading: const Icon(Icons.info_outline_rounded),
              title: const Text('Bronnen, disclaimer & opslag'),
              subtitle: const Text('Overheidsbronnen & USB-stick optie'),
              onTap: () {
                Navigator.of(context).pop();
                showStickSettingsSheet(context);
              },
            ),

            const Divider(),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
              child: Text(
                'Instellingen (binnenkort)',
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const ListTile(
              enabled: false,
              leading: Icon(Icons.notifications_outlined),
              title: Text('Meldingen & testalerts'),
              subtitle: Text('Binnenkort beschikbaar'),
            ),
            const ListTile(
              enabled: false,
              leading: Icon(Icons.share_outlined),
              title: Text('Noodplan & contacten delen'),
              subtitle: Text('Binnenkort beschikbaar'),
            ),
            const ListTile(
              enabled: false,
              leading: Icon(Icons.text_fields_rounded),
              title: Text('Tekstgrootte & toegankelijkheid'),
              subtitle: Text('Binnenkort beschikbaar'),
            ),
          ],
        ),
      ),
    );
  }
}
