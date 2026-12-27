import 'package:material_ui/material_ui.dart';

import '../../app/app_state.dart';
import '../../core/models/paraat_models.dart';
import '../guides/category_guides_page.dart';
import '../home/home_page.dart';
import '../knowledge/knowledge_base_page.dart';
import '../maps/offline_map_page.dart';
import '../noodplan/noodplan_page.dart';
import '../search/global_search_page.dart';
import '../settings/stick_settings_sheet.dart';

class ParaatShell extends StatefulWidget {
  const ParaatShell({super.key});

  @override
  State<ParaatShell> createState() => _ParaatShellState();
}

class _ParaatShellState extends State<ParaatShell> {
  bool _mapTabVisited = false;

  static const _destinations = <({String label, IconData icon})>[
    (label: 'Start', icon: Icons.shield_rounded),
    (label: 'Noodplan', icon: Icons.assignment_turned_in_rounded),
    (label: 'EHBO', icon: Icons.medical_services_rounded),
    (label: 'Nood', icon: Icons.warning_amber_rounded),
    (label: 'Kaarten', icon: Icons.map_rounded),
    (label: 'Kennis', icon: Icons.menu_book_rounded),
  ];

  Widget _buildBody(ParaatAppState appState, ThemeData theme) {
    if (appState.isLoading) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 14),
            Text('PARAAT Nederland laden...'),
          ],
        ),
      );
    }

    if (appState.errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.error_outline_rounded,
                size: 52,
                color: theme.colorScheme.error,
              ),
              const SizedBox(height: 12),
              Text(
                appState.errorMessage!,
                textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: appState.useBuiltInLibrary,
                icon: const Icon(Icons.restore_rounded),
                label: const Text('Standaard bibliotheek herstellen'),
              ),
            ],
          ),
        ),
      );
    }

    if (appState.selectedNavIndex == 4) {
      _mapTabVisited = true;
    }

    return IndexedStack(
      index: appState.selectedNavIndex,
      children: [
        const HomePage(),
        const NoodplanPage(),
        const CategoryGuidesPage(category: ParaatCategory.ehbo),
        const CategoryGuidesPage(
          category: ParaatCategory.noodsituaties,
          secondaryCategory: ParaatCategory.survival,
        ),
        _mapTabVisited ? const OfflineMapPage() : const SizedBox.shrink(),
        const KnowledgeBasePage(),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final appState = ParaatScope.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isWide = MediaQuery.sizeOf(context).width >= 840;
    final isOnline = appState.isOnline;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: scheme.primary,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                Icons.shield_rounded,
                color: scheme.onPrimary,
                size: 20,
              ),
            ),
            const SizedBox(width: 10),
            const Text('PARAAT'),
            if (isWide) ...[
              const SizedBox(width: 12),
              InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: appState.isRefreshingLive
                    ? null
                    : appState.refreshLiveData,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerHigh,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: scheme.outlineVariant),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        isOnline == false
                            ? Icons.cloud_off_rounded
                            : Icons.cloud_done_rounded,
                        size: 14,
                        color: isOnline == false
                            ? scheme.error
                            : Colors.greenAccent,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        isOnline == false
                            ? 'Nederland • Offline'
                            : 'Nederland • Live',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Zoeken (online & offline)',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const GlobalSearchPage(),
                ),
              );
            },
            icon: const Icon(Icons.search_rounded),
          ),
          IconButton(
            tooltip: 'Bronvermelding, disclaimer & instellingen',
            onPressed: () => showStickSettingsSheet(context),
            icon: const Icon(Icons.info_outline_rounded),
          ),
          IconButton(
            tooltip: appState.themeMode == ThemeMode.dark
                ? 'Licht thema (zonlicht)'
                : 'Donker thema (batterijbesparing)',
            onPressed: appState.toggleThemeMode,
            icon: Icon(
              appState.themeMode == ThemeMode.dark
                  ? Icons.light_mode_rounded
                  : Icons.dark_mode_rounded,
            ),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: isWide
          ? Row(
              children: [
                NavigationRail(
                  selectedIndex: appState.selectedNavIndex,
                  onDestinationSelected: appState.selectNavIndex,
                  labelType: NavigationRailLabelType.all,
                  destinations: [
                    for (final d in _destinations)
                      NavigationRailDestination(
                        icon: Icon(d.icon),
                        label: Text(d.label),
                      ),
                  ],
                ),
                const VerticalDivider(width: 1),
                Expanded(child: _buildBody(appState, theme)),
              ],
            )
          : _buildBody(appState, theme),
      bottomNavigationBar: isWide
          ? null
          : NavigationBar(
              selectedIndex: appState.selectedNavIndex,
              onDestinationSelected: appState.selectNavIndex,
              destinations: [
                for (final d in _destinations)
                  NavigationDestination(icon: Icon(d.icon), label: d.label),
              ],
            ),
    );
  }
}
