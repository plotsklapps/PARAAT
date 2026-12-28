import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import 'constants/app_constants.dart';
import 'screens/shellscreen/shell_screen.dart';
import 'state/paraat_app_state.dart';
import 'state/paraat_scope.dart';
import 'theme/flexscheme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ParaatApp());
}

class ParaatApp extends StatefulWidget {
  const ParaatApp({super.key, this.state});

  final ParaatAppState? state;

  @override
  State<ParaatApp> createState() => _ParaatAppState();
}

class _ParaatAppState extends State<ParaatApp> with WidgetsBindingObserver {
  late final ParaatAppState _appState;
  late final bool _ownsState;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_enableWakelock());
    _ownsState = widget.state == null;
    _appState = widget.state ?? ParaatAppState();
    if (_appState.library.manifest == null) {
      unawaited(_appState.initialize());
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_enableWakelock());
    }
  }

  Future<void> _enableWakelock() async {
    try {
      await WakelockPlus.enable();
    } catch (_) {
      // In test- of niet-ondersteunde omgevingen veilig negeren.
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (_ownsState) {
      _appState.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ParaatScope(
      state: _appState,
      child: ValueListenableBuilder<ThemeMode>(
        valueListenable: _appState.theme,
        builder: (context, themeMode, _) {
          return MaterialApp(
            title: ParaatConstants.appName,
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light,
            darkTheme: AppTheme.dark,
            themeMode: themeMode,
            home: const ShellScreen(),
          );
        },
      ),
    );
  }
}
