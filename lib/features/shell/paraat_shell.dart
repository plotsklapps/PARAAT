import 'package:material_ui/material_ui.dart';

import '../../app/app_state.dart';
import '../../core/constants/app_constants.dart';
import '../../core/models/paraat_models.dart';
import '../../core/widgets/paraat_common_widgets.dart';
import '../guides/category_guides_page.dart';
import '../home/home_page.dart';
import '../knowledge/knowledge_base_page.dart';
import '../maps/offline_map_page.dart';
import '../news/news_page.dart';
import '../noodplan/noodplan_page.dart';
import '../radio/emergency_radio_page.dart';
import '../radio/widgets/appbar_radio_button.dart';
import 'paraat_drawer.dart';

class ParaatShell extends StatefulWidget {
  const ParaatShell({super.key});

  @override
  State<ParaatShell> createState() => _ParaatShellState();
}

class _ParaatShellState extends State<ParaatShell>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  bool _mapTabVisited = false;
  ParaatAppState? _attachedState;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: ParaatTab.values.length,
      vsync: this,
    );
    _tabController.addListener(_handleTabControllerChange);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final appState = ParaatScope.of(context);
    if (!identical(_attachedState, appState)) {
      _attachedState?.removeListener(_syncTabFromAppState);
      _attachedState = appState;
      appState.addListener(_syncTabFromAppState);
      _syncTabFromAppState();
    }
  }

  void _handleTabControllerChange() {
    final appState = _attachedState;
    if (appState == null) return;
    final idx = _tabController.index;
    if (idx == ParaatTab.kaarten.index && !_mapTabVisited) {
      setState(() => _mapTabVisited = true);
    }
    if (appState.selectedNavIndex != idx) {
      appState.selectNavIndex(idx);
    }
  }

  void _syncTabFromAppState() {
    final appState = _attachedState;
    if (appState == null) return;
    final target = appState.selectedNavIndex.clamp(
      0,
      ParaatTab.values.length - 1,
    );
    if (target == ParaatTab.kaarten.index && !_mapTabVisited) {
      _mapTabVisited = true;
    }
    if (_tabController.index != target) {
      _tabController.animateTo(target);
    }
  }

  @override
  void dispose() {
    _attachedState?.removeListener(_syncTabFromAppState);
    _tabController
      ..removeListener(_handleTabControllerChange)
      ..dispose();
    super.dispose();
  }

  Widget _buildBody(ParaatAppState appState, ThemeData theme) {
    if (appState.isLoading) {
      return const ParaatLoadingView(message: 'PARAAT Nederland laden...');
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

    if (appState.selectedNavIndex == ParaatTab.kaarten.index) {
      _mapTabVisited = true;
    }

    final onMapTab = appState.selectedNavIndex == ParaatTab.kaarten.index;

    return TabBarView(
      controller: _tabController,
      // Op Kaarten staat horizontaal swipen uit zodat pannen op de kaart niet botst met tab-swipen.
      physics: onMapTab ? const NeverScrollableScrollPhysics() : null,
      children: [
        const _KeepAliveTab(child: HomePage()),
        const _KeepAliveTab(child: NewsPage()),
        const _KeepAliveTab(child: NoodplanPage()),
        const _KeepAliveTab(
          child: CategoryGuidesPage(category: ParaatCategory.ehbo),
        ),
        const _KeepAliveTab(
          child: CategoryGuidesPage(category: ParaatCategory.noodsituaties),
        ),
        const _KeepAliveTab(
          child: CategoryGuidesPage(category: ParaatCategory.survival),
        ),
        _KeepAliveTab(
          child: _mapTabVisited
              ? const OfflineMapPage()
              : const SizedBox.shrink(),
        ),
        const _KeepAliveTab(child: EmergencyRadioPage()),
        const _KeepAliveTab(child: KnowledgeBasePage()),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final appState = ParaatScope.of(context);
    final theme = Theme.of(context);

    return Scaffold(
      drawer: const ParaatDrawer(),
      appBar: AppBar(
        centerTitle: true,
        leading: Builder(
          builder: (drawerCtx) => IconButton(
            tooltip: 'Menu openen',
            onPressed: () => Scaffold.of(drawerCtx).openDrawer(),
            icon: Badge(
              isLabelVisible: appState.hasPendingUpdates,
              smallSize: 8,
              child: const Icon(Icons.menu_rounded),
            ),
          ),
        ),
        title: const ParaatAppBarTitle(),
        actions: const [ParaatHomeActionButton(), SizedBox(width: 4)],
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          indicatorWeight: 3,
          tabs: [
            for (final tab in ParaatTab.values)
              Tab(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(tab.icon, size: 18),
                    const SizedBox(width: 6),
                    Text(tab.label),
                  ],
                ),
              ),
          ],
        ),
      ),
      body: _buildBody(appState, theme),
    );
  }
}

class _KeepAliveTab extends StatefulWidget {
  const _KeepAliveTab({required this.child});

  final Widget child;

  @override
  State<_KeepAliveTab> createState() => _KeepAliveTabState();
}

class _KeepAliveTabState extends State<_KeepAliveTab>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}
