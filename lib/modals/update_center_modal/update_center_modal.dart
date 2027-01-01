import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../constants/app_constants.dart';
import '../../services/maps/map_download_service.dart';
import '../../services/radio/radio_stream_updater.dart';
import '../../state/ikredme_scope.dart';
import '../../state/update_center_controller.dart';
import '../../utils/ui_helpers.dart';
import '../../widgets/ikredme_button_spinner.dart';
import '../../widgets/ikredme_inline_loading_banner.dart';
import '../ikredme_bottom_sheet.dart';
import 'widgets/update_row_card.dart';

/// Opent het gecentraliseerde IkRedMe Updatecentrum als ModalBottomSheet.
///
/// Controleert automatisch welke onderdelen een update nodig hebben (KNMI &
/// Rijksoverheid, NOS nieuws, Offline kaart van Nederland, Noodlocaties en
/// Noodradio zenderstreams) en werkt met 1 knop uitsluitend verouderde
/// onderdelen bij.
Future<void> showIkRedMeUpdateCenterSheet(
  BuildContext context, {
  MapDownloadService? mapService,
  RadioStreamUpdateService? radioUpdateService,
}) {
  return showIkRedMeModalBottomSheet<void>(
    context: context,
    builder: (_) => _IkRedMeUpdateCenterSheet(
      mapService: mapService,
      radioUpdateService: radioUpdateService,
    ),
  );
}

class _IkRedMeUpdateCenterSheet extends StatefulWidget {
  const _IkRedMeUpdateCenterSheet({this.mapService, this.radioUpdateService});

  final MapDownloadService? mapService;
  final RadioStreamUpdateService? radioUpdateService;

  @override
  State<_IkRedMeUpdateCenterSheet> createState() =>
      _IkRedMeUpdateCenterSheetState();
}

class _IkRedMeUpdateCenterSheetState extends State<_IkRedMeUpdateCenterSheet> {
  UpdateCenterController? _controller;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_controller == null) {
      final controller = UpdateCenterController(
        appState: IkRedMeScope.read(context),
        mapService: widget.mapService,
        radioUpdateService: widget.radioUpdateService,
      );
      _controller = controller;
      unawaited(controller.checkAllUpdates());
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final pending = controller.pendingCount;
        final checking = controller.checking;
        final updatingAll = controller.updatingAll;
        final bannerMessage = controller.bannerMessage;
        final bannerIsError = controller.bannerIsError;

        return IkRedMeBottomSheetFrame(
          icon: Icons.system_update_alt_rounded,
          title: 'Updates voor ${IkRedMeConstants.appName}',
          subtitle:
              'Offline kaart, noodlocaties & radiozenders worden 1× per kwartaal vernieuwd',
          footer: Row(
            children: [
              if (pending > 0 || updatingAll)
                Expanded(
                  child: FilledButton.icon(
                    onPressed: (checking || updatingAll)
                        ? null
                        : controller.updateAllPending,
                    icon: updatingAll
                        ? IkRedMeButtonSpinner(size: 18, color: scheme.onPrimary)
                        : const Icon(Icons.download_rounded),
                    label: Text(
                      updatingAll
                          ? 'Bezig met bijwerken...'
                          : 'Werk updates bij ($pending)',
                    ),
                  ),
                )
              else
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: (checking || updatingAll)
                        ? null
                        : controller.checkAllUpdates,
                    icon: checking
                        ? const IkRedMeButtonSpinner(size: 18)
                        : const Icon(Icons.refresh_rounded),
                    label: Text(
                      checking ? 'Controleren...' : 'Opnieuw controleren',
                    ),
                  ),
                ),
            ],
          ),
          body: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (checking) ...[
                const IkRedMeInlineLoadingBanner(
                  message:
                      'Controleren welke onderdelen een update klaar hebben staan...',
                ),
                const SizedBox(height: 12),
              ] else if (controller.allUpToDate && bannerMessage == null) ...[
                Card(
                  color: ikRedMeSuccessColor(scheme).withValues(alpha: 0.14),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        Icon(
                          Icons.check_circle_rounded,
                          color: ikRedMeSuccessColor(scheme),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Alles is up-to-date! Alle onderdelen op dit toestel zijn actueel.',
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ],

              UpdateRowCard(
                icon: Icons.campaign_rounded,
                title: 'NL-Alert & KNMI-meldingen',
                state: controller.liveGovState,
              ),
              const SizedBox(height: 8),
              UpdateRowCard(
                icon: Icons.newspaper_rounded,
                title: 'NOS Nieuwsberichten',
                state: controller.newsState,
              ),
              const SizedBox(height: 8),
              UpdateRowCard(
                icon: Icons.map_rounded,
                title: 'Offline kaart van Nederland',
                state: controller.mapState,
              ),
              const SizedBox(height: 8),
              UpdateRowCard(
                icon: Icons.place_rounded,
                title: 'Nederlandse noodlocaties',
                state: controller.placesState,
              ),
              const SizedBox(height: 8),
              UpdateRowCard(
                icon: Icons.radio_rounded,
                title: 'Noodradio zenderstreams',
                state: controller.radioState,
              ),

              const SizedBox(height: 10),
              Text(
                'Tip: haal kwartaalupdates binnen zolang je internet (bij voorkeur wifi) hebt, zodat alles offline voor je klaarstaat.',
                style: theme.textTheme.bodySmall,
              ),

              if (bannerMessage != null) ...[
                const SizedBox(height: 12),
                Card(
                  color: bannerIsError
                      ? scheme.errorContainer.withValues(alpha: 0.45)
                      : scheme.secondaryContainer,
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Text(
                      bannerMessage,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: bannerIsError
                            ? scheme.onErrorContainer
                            : scheme.onSecondaryContainer,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
