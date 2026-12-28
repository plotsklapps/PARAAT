import 'package:material_ui/material_ui.dart';

import '../../constants/app_constants.dart';
import '../../state/navigation_controller.dart';
import '../../state/paraat_scope.dart';
import '../../widgets/appbar_radio_chip.dart';
import '../../widgets/paraat_home_action_button.dart';
import 'widgets/paraat_drawer.dart';
import 'widgets/shell_tab_body.dart';

class ShellScreen extends StatefulWidget {
  const ShellScreen({super.key});

  @override
  State<ShellScreen> createState() => _ShellScreenState();
}

class _ShellScreenState extends State<ShellScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  bool _mapTabVisited = false;
  NavigationController? _attachedNav;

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
    final nav = ParaatScope.of(context).navigation;
    if (!identical(_attachedNav, nav)) {
      _attachedNav?.removeListener(_syncTabFromNavigation);
      _attachedNav = nav;
      nav.addListener(_syncTabFromNavigation);
      _syncTabFromNavigation();
    }
  }

  void _handleTabControllerChange() {
    final nav = _attachedNav;
    if (nav == null) return;
    final idx = _tabController.index;
    if (idx == ParaatTab.kaarten.index && !_mapTabVisited) {
      setState(() => _mapTabVisited = true);
    }
    if (nav.selectedIndex != idx) {
      nav.selectTab(idx);
    }
  }

  void _syncTabFromNavigation() {
    final nav = _attachedNav;
    if (nav == null) return;
    final target = nav.selectedIndex.clamp(0, ParaatTab.values.length - 1);
    if (target == ParaatTab.kaarten.index && !_mapTabVisited) {
      _mapTabVisited = true;
    }
    if (_tabController.index != target) {
      _tabController.animateTo(target);
    }
  }

  @override
  void dispose() {
    _attachedNav?.removeListener(_syncTabFromNavigation);
    _tabController
      ..removeListener(_handleTabControllerChange)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final appState = ParaatScope.of(context);
    if (appState.navigation.selectedIndex == ParaatTab.kaarten.index) {
      _mapTabVisited = true;
    }

    return Scaffold(
      drawer: const ParaatDrawer(),
      appBar: AppBar(
        centerTitle: true,
        leading: Builder(
          builder: (drawerCtx) => IconButton(
            tooltip: 'Menu openen',
            onPressed: () => Scaffold.of(drawerCtx).openDrawer(),
            icon: Badge(
              isLabelVisible: appState.updates.hasPendingUpdates,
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
      body: ShellTabBody(
        appState: appState,
        tabController: _tabController,
        mapTabVisited: _mapTabVisited,
      ),
    );
  }
}
