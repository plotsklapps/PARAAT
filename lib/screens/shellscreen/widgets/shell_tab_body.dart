import 'package:material_ui/material_ui.dart';

import '../../../constants/app_constants.dart';
import '../../../models/paraat_category.dart';
import '../../../state/paraat_app_state.dart';
import '../../../widgets/paraat_loading_view.dart';
import '../../ehboscreen/ehbo_screen.dart';
import '../../guidesscreen/guides_screen.dart';
import '../../homescreen/home_screen.dart';
import '../../knowledgescreen/knowledge_screen.dart';
import '../../mapscreen/map_screen.dart';
import '../../newsscreen/news_screen.dart';
import '../../noodplanscreen/noodplan_screen.dart';
import '../../radioscreen/radio_screen.dart';
import 'keep_alive_tab.dart';

class ShellTabBody extends StatelessWidget {
  const ShellTabBody({
    super.key,
    required this.appState,
    required this.tabController,
    required this.mapTabVisited,
  });

  final ParaatAppState appState;
  final TabController tabController;
  final bool mapTabVisited;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final library = appState.library;

    if (library.isLoading) {
      return const ParaatLoadingView(
        message: '${ParaatConstants.appName} laden...',
      );
    }

    if (library.errorMessage != null) {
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
                library.errorMessage!,
                textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: library.useBuiltInLibrary,
                icon: const Icon(Icons.restore_rounded),
                label: const Text('Standaard bibliotheek herstellen'),
              ),
            ],
          ),
        ),
      );
    }

    final onMapTab =
        appState.navigation.selectedIndex == ParaatTab.kaarten.index;

    return TabBarView(
      controller: tabController,
      physics: onMapTab ? const NeverScrollableScrollPhysics() : null,
      children: [
        const KeepAliveTab(child: HomeScreen()),
        const KeepAliveTab(child: NewsScreen()),
        const KeepAliveTab(child: NoodplanScreen()),
        const KeepAliveTab(child: EhboScreen()),
        const KeepAliveTab(
          child: GuidesScreen(category: ParaatCategory.noodsituaties),
        ),
        const KeepAliveTab(
          child: GuidesScreen(category: ParaatCategory.survival),
        ),
        KeepAliveTab(
          child: mapTabVisited ? const MapScreen() : const SizedBox.shrink(),
        ),
        const KeepAliveTab(child: RadioScreen()),
        const KeepAliveTab(child: KnowledgeScreen()),
      ],
    );
  }
}
