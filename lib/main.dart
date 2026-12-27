import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'app/app_state.dart';
import 'app/theme.dart';
import 'features/shell/paraat_shell.dart';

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

class _ParaatAppState extends State<ParaatApp> {
  late final ParaatAppState _appState;
  late final bool _ownsState;

  @override
  void initState() {
    super.initState();
    _ownsState = widget.state == null;
    _appState = widget.state ?? ParaatAppState();
    if (_appState.manifest == null) {
      unawaited(_appState.initialize());
    }
  }

  @override
  void dispose() {
    if (_ownsState) {
      _appState.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ParaatScope(
      state: _appState,
      child: ListenableBuilder(
        listenable: _appState,
        builder: (context, _) {
          return MaterialApp(
            title: 'PARAAT',
            debugShowCheckedModeBanner: false,
            theme: ParaatTheme.light(),
            darkTheme: ParaatTheme.dark(),
            themeMode: _appState.themeMode,
            home: const ParaatShell(),
          );
        },
      ),
    );
  }
}
