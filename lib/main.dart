import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import 'constants/app_constants.dart';
import 'screens/shellscreen/shell_screen.dart';
import 'state/ikredme_app_state.dart';
import 'state/ikredme_scope.dart';
import 'theme/flexscheme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const IkRedMeApp());
}

class IkRedMeApp extends StatefulWidget {
  const IkRedMeApp({super.key, this.state});

  final IkRedMeAppState? state;

  @override
  State<IkRedMeApp> createState() => _IkRedMeAppState();
}

class _IkRedMeAppState extends State<IkRedMeApp> with WidgetsBindingObserver {
  late final IkRedMeAppState _appState;
  late final bool _ownsState;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_enableWakelock());
    _ownsState = widget.state == null;
    _appState = widget.state ?? IkRedMeAppState();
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
    return IkRedMeScope(
      state: _appState,
      child: ValueListenableBuilder<ThemeMode>(
        valueListenable: _appState.theme,
        builder: (context, themeMode, _) {
          return MaterialApp(
            title: IkRedMeConstants.appName,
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
