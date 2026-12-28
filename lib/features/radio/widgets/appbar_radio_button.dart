import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../app/app_state.dart';
import '../../../core/widgets/paraat_common_widgets.dart';
import '../emergency_radio_page.dart';

/// AppBar-knop voor de Noodradio.
///
/// - Wanneer inactief: compact radio-icoon.
/// - Wanneer een zender actief is (spelend, ladend of gepauzeerd): verandert
///   in een compacte pill met verkorte zendernaam en directe play/pause-knop,
///   zodat de speler binnen de hele app bedienbaar blijft tijdens het zoeken.
class AppBarRadioButton extends StatelessWidget {
  const AppBarRadioButton({super.key});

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
          return IconButton(
            visualDensity: VisualDensity.compact,
            tooltip: 'Noodradio',
            onPressed: () =>
                pushParaatPage<void>(context, const EmergencyRadioPage()),
            icon: const Icon(Icons.radio_rounded),
          );
        }

        final isPlaying = radio.isPlaying;
        final isConnecting = radio.isConnecting;
        final pillBg = isPlaying
            ? scheme.primaryContainer
            : scheme.surfaceContainerHighest;
        final pillFg = isPlaying ? scheme.onPrimaryContainer : scheme.onSurface;

        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
          child: Material(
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
                  onTap: () =>
                      pushParaatPage<void>(context, const EmergencyRadioPage()),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(10, 6, 4, 6),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (isConnecting)
                          ParaatButtonSpinner(size: 13, color: pillFg)
                        else
                          Icon(
                            isPlaying
                                ? Icons.graphic_eq_rounded
                                : Icons.radio_rounded,
                            size: 15,
                            color: isPlaying ? scheme.primary : pillFg,
                          ),
                        const SizedBox(width: 6),
                        ConstrainedBox(
                          constraints: BoxConstraints(
                            maxWidth: MediaQuery.sizeOf(context).width < 410
                                ? 62
                                : 96,
                          ),
                          child: Text(
                            station.shortName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelMedium?.copyWith(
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
                  constraints: const BoxConstraints(
                    minWidth: 32,
                    minHeight: 32,
                  ),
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
          ),
        );
      },
    );
  }
}
