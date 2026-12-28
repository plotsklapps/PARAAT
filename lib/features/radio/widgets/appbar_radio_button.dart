import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../app/app_state.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/widgets/paraat_common_widgets.dart';

/// Gecentreerde titel voor de hoofd-AppBar.
///
/// - Wanneer de Noodradio inactief is: toont het woord `PARAAT` in `scheme.primary`.
/// - Wanneer de Noodradio actief is (spelend, verbindend of gepauzeerd): toont
///   op exact dezelfde plek de compacte radio-pill met zendernaam en directe
///   play/pause-knop. Tikken op de zendernaam opent het Noodradio-tabblad.
class ParaatAppBarTitle extends StatelessWidget {
  const ParaatAppBarTitle({super.key});

  @override
  Widget build(BuildContext context) {
    final appState = ParaatScope.of(context);
    final radio = appState.radio;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return ListenableBuilder(
      listenable: radio,
      builder: (context, _) {
        final station = radio.currentStation;
        if (!radio.hasActiveSession || station == null) {
          return Text(
            'PARAAT',
            style: theme.textTheme.titleLarge?.copyWith(
              color: scheme.primary,
              fontWeight: FontWeight.w900,
              letterSpacing: 1.0,
            ),
          );
        }

        final isPlaying = radio.isPlaying;
        final isConnecting = radio.isConnecting;
        final pillBg = isPlaying
            ? scheme.primaryContainer
            : scheme.surfaceContainerHighest;
        final pillFg = isPlaying ? scheme.onPrimaryContainer : scheme.onSurface;

        return Material(
          color: pillBg,
          shape: StadiumBorder(
            side: BorderSide(
              color: isPlaying ? scheme.primary : scheme.outlineVariant,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              InkWell(
                onTap: () {
                  appState.selectNavIndex(ParaatTab.noodradio.index);
                  Navigator.of(context).popUntil((route) => route.isFirst);
                },
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 6, 6, 6),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (isConnecting)
                        ParaatButtonSpinner(size: 14, color: pillFg)
                      else
                        Icon(
                          isPlaying
                              ? Icons.graphic_eq_rounded
                              : Icons.radio_rounded,
                          size: 16,
                          color: isPlaying ? scheme.primary : pillFg,
                        ),
                      const SizedBox(width: 6),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 140),
                        child: Text(
                          station.shortName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: pillFg,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
                tooltip: isPlaying ? 'Pauzeer radio' : 'Hervat radio',
                onPressed: isConnecting
                    ? null
                    : () => unawaited(
                        radio.togglePlayPause(
                          isOffline: appState.isOnline == false,
                        ),
                      ),
                icon: Icon(
                  isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                  size: 18,
                  color: pillFg,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
