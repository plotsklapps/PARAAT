import 'package:material_ui/material_ui.dart';

import '../../app/app_state.dart';
import '../../core/widgets/paraat_common_widgets.dart';
import '../search/global_search_page.dart';
import '../settings/stick_settings_sheet.dart';
import '../updates/update_center_sheet.dart';

/// Zijmenu (Drawer) linksboven in PARAAT met alle verplaatste AppBar-acties,
/// thema-instelling, bronnen/disclaimer en tijdelijke placeholders.
class ParaatDrawer extends StatelessWidget {
  const ParaatDrawer({super.key});

  @override
  Widget build(BuildContext context) {
    final appState = ParaatScope.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = appState.themeMode == ThemeMode.dark;
    final isOnline = appState.isOnline;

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
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: scheme.primary,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          Icons.shield_rounded,
                          color: scheme.onPrimary,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'PARAAT',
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
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  OnlineStatusBadge(
                    isOnline: isOnline,
                    isLoading: appState.isRefreshingLive,
                    label: appState.isRefreshingLive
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
                isLabelVisible: appState.hasPendingUpdates,
                smallSize: 8,
                child: const Icon(Icons.system_update_alt_rounded),
              ),
              title: const Text('Updates'),
              subtitle: Text(
                appState.hasPendingUpdates
                    ? (appState.pendingUpdatesSummary ??
                          '${appState.pendingUpdatesCount} update(s) beschikbaar')
                    : 'Kaart, noodlocaties, zenders, NL-Alert & nieuws',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              onTap: () {
                Navigator.of(context).pop();
                showParaatUpdateCenterSheet(context);
              },
            ),
            ListTile(
              leading: const Icon(Icons.search_rounded),
              title: const Text('Zoeken'),
              subtitle: const Text('Gidsen, PDF’s, video’s & noodlocaties'),
              onTap: () {
                Navigator.of(context).pop();
                pushParaatPage<void>(context, const GlobalSearchPage());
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
              onChanged: (_) => appState.toggleThemeMode(),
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
                  color: scheme.onSurfaceVariant,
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
