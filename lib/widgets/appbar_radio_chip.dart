import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../constants/app_constants.dart';
import '../state/ikredme_scope.dart';
import 'ikredme_button_spinner.dart';

/// Gecentreerde titel voor de hoofd-AppBar.
///
/// - Wanneer de Noodradio inactief is: toont het woord `IkRedMe` in `scheme.primary`.
/// - Wanneer de Noodradio actief is (spelend, verbindend of gepauzeerd): toont
///   op exact dezelfde plek de compacte radio-pill met zendernaam en directe
///   play/pause-knop. Tikken op de zendernaam opent het Noodradio-tabblad.
class IkRedMeAppBarTitle extends StatelessWidget {
  const IkRedMeAppBarTitle({super.key});

  @override
  Widget build(BuildContext context) {
    final appState = IkRedMeScope.of(context);
    final radio = appState.radio;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return ListenableBuilder(
      listenable: radio,
      builder: (context, _) {
        final station = radio.currentStation;
        if (!radio.hasActiveSession || station == null) {
          return Text(
            IkRedMeConstants.appName,
            style: theme.textTheme.titleLarge?.copyWith(
              color: scheme.primary,
              fontWeight: FontWeight.w900,
              letterSpacing: 1.0,
            ),
          );
        }

        final isPlaying = radio.isPlaying;
        final isConnecting = radio.isConnecting;

        return InputChip(
          selected: isPlaying,
          showCheckmark: false,
          visualDensity: VisualDensity.compact,
          avatar: isConnecting
              ? const IkRedMeButtonSpinner(size: 14)
              : Icon(
                  isPlaying ? Icons.graphic_eq_rounded : Icons.radio_rounded,
                  size: 16,
                ),
          label: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 140),
            child: Text(
              station.shortName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          onPressed: () {
            appState.navigation.selectTab(IkRedMeTab.noodradio.index);
            Navigator.of(context).popUntil((route) => route.isFirst);
          },
          deleteIcon: Icon(
            isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
            size: 18,
          ),
          deleteButtonTooltipMessage: isPlaying
              ? 'Pauzeer radio'
              : 'Hervat radio',
          onDeleted: isConnecting
              ? null
              : () => unawaited(
                  radio.togglePlayPause(
                    isOffline: appState.live.isOnline == false,
                  ),
                ),
        );
      },
    );
  }
}
