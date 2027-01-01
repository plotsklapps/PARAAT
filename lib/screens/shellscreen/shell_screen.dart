import 'package:material_ui/material_ui.dart';

import '../../constants/app_constants.dart';
import '../../state/ikredme_scope.dart';
import '../../state/navigation_controller.dart';
import '../../utils/ui_helpers.dart';
import '../../widgets/appbar_radio_chip.dart';
import '../../widgets/ikredme_home_action_button.dart';
import 'widgets/ikredme_drawer.dart';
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
      length: IkRedMeTab.values.length,
      vsync: this,
    );
    _tabController.addListener(_handleTabControllerChange);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final nav = IkRedMeScope.of(context).navigation;
    if (!identical(_attachedNav, nav)) {
      _attachedNav?.removeListener(_syncTabFromNavigation);
      _attachedNav = nav;
      nav.addListener(_syncTabFromNavigation);
      _syncTabFromNavigation();
    }
  }

  void _handleTabControllerChange() {
    dismissKeyboard();
    final nav = _attachedNav;
    if (nav == null) return;
    final idx = _tabController.index;
    if (idx == IkRedMeTab.kaarten.index && !_mapTabVisited) {
      setState(() => _mapTabVisited = true);
    }
    if (nav.selectedIndex != idx) {
      nav.selectTab(idx);
    }
  }

  void _syncTabFromNavigation() {
    final nav = _attachedNav;
    if (nav == null) return;
    final target = nav.selectedIndex.clamp(0, IkRedMeTab.values.length - 1);
    if (target == IkRedMeTab.kaarten.index && !_mapTabVisited) {
      _mapTabVisited = true;
    }
    if (_tabController.index != target) {
      dismissKeyboard();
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
    final appState = IkRedMeScope.of(context);
    if (appState.navigation.selectedIndex == IkRedMeTab.kaarten.index) {
      _mapTabVisited = true;
    }

    return Scaffold(
      drawer: const IkRedMeDrawer(),
      onDrawerChanged: (isOpened) {
        if (isOpened) dismissKeyboard();
      },
      appBar: AppBar(
        centerTitle: true,
        leading: Builder(
          builder: (drawerCtx) => IconButton(
            tooltip: 'Menu openen',
            onPressed: () {
              dismissKeyboard();
              Scaffold.of(drawerCtx).openDrawer();
            },
            icon: Badge(
              isLabelVisible: appState.updates.hasPendingUpdates,
              smallSize: 8,
              child: const Icon(Icons.menu_rounded),
            ),
          ),
        ),
        title: const IkRedMeAppBarTitle(),
        actions: const [IkRedMeHomeActionButton(), SizedBox(width: 4)],
        bottom: TabBar(
          controller: _tabController,
          onTap: (_) => dismissKeyboard(),
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          indicatorWeight: 3,
          tabs: [
            for (final tab in IkRedMeTab.values)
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
