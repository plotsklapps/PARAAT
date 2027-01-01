import 'package:material_ui/material_ui.dart';

import '../constants/app_constants.dart';
import '../data/nl_provinces.dart';
import '../state/ikredme_scope.dart';
import '../utils/external_launcher.dart';
import '../widgets/ikredme_button_spinner.dart';
import 'ikredme_bottom_sheet.dart';

Future<void> showStickSettingsSheet(BuildContext context) {
  return showIkRedMeModalBottomSheet<void>(
    context: context,
    builder: (context) => const _AppInfoAndSettingsSheet(),
  );
}

class _AppInfoAndSettingsSheet extends StatefulWidget {
  const _AppInfoAndSettingsSheet();

  @override
  State<_AppInfoAndSettingsSheet> createState() =>
      _AppInfoAndSettingsSheetState();
}

class _AppInfoAndSettingsSheetState extends State<_AppInfoAndSettingsSheet> {
  bool _busy = false;
  String? _statusMessage;

  Future<void> _connectStick() async {
    setState(() {
      _busy = true;
      _statusMessage = null;
    });
    final library = IkRedMeScope.read(context).library;
    final error = await library.connectExternalStick();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _statusMessage = error ?? 'Externe IkRedMe-map of USB-stick gekoppeld.';
    });
  }

  Future<void> _resetBuiltIn() async {
    setState(() {
      _busy = true;
      _statusMessage = null;
    });
    await IkRedMeScope.read(context).library.useBuiltInLibrary();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _statusMessage =
          'Teruggeschakeld naar de ingebouwde Nederlandse bibliotheek.';
    });
  }

  @override
  Widget build(BuildContext context) {
    final appState = IkRedMeScope.of(context);
    final library = appState.library;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final manifest = library.manifest;
    final storage = library.storage;
    final ehboTopicCount = appState.handbook.ehbo?.totalTopicCount ?? 0;
    final overlevenTopicCount =
        appState.handbook.overleven?.totalTopicCount ?? 0;

    return IkRedMeBottomSheetFrame(
      icon: Icons.shield_rounded,
      title: 'Over ${IkRedMeConstants.appName} & Bronnen',
      subtitle: IkRedMeConstants.websiteUrl,
      body: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Card(
            color: scheme.errorContainer.withValues(alpha: 0.35),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.gavel_rounded, size: 18, color: scheme.error),
                      const SizedBox(width: 8),
                      Text(
                        'Onafhankelijke app (Disclaimer)',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    IkRedMeNetherlandsData.appStoreDisclaimer,
                    style: theme.textTheme.bodySmall?.copyWith(height: 1.45),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'Gebruikte officiële Nederlandse bronnen (CC0 / Open Data)',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Card(
            child: Column(
              children: [
                for (
                  var i = 0;
                  i < IkRedMeNetherlandsData.officialLinks.length;
                  i++
                ) ...[
                  Builder(
                    builder: (context) {
                      final link = IkRedMeNetherlandsData.officialLinks[i];
                      return ListTile(
                        dense: true,
                        title: Text(
                          link.title,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(link.url),
                        trailing: const Icon(
                          Icons.open_in_new_rounded,
                          size: 18,
                        ),
                        onTap: () => launchExternalUrl(context, link.url),
                      );
                    },
                  ),
                  if (i < IkRedMeNetherlandsData.officialLinks.length - 1)
                    const Divider(height: 1),
                ],
                const Divider(height: 1),
                ListTile(
                  dense: true,
                  title: const Text(
                    'Kadaster / PDOK (BRT-Achtergrondkaart & Locatieserver)',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: const Text(
                    '${IkRedMeConstants.pdokCopyrightUrl} • CC-BY 4.0',
                  ),
                  trailing: const Icon(Icons.open_in_new_rounded, size: 18),
                  onTap: () => launchExternalUrl(
                    context,
                    IkRedMeConstants.pdokCopyrightUrl,
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  dense: true,
                  title: const Text(
                    'openrouteservice.org by HeiGIT (Routeberekening)',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: const Text(
                    '${IkRedMeConstants.orsCopyrightUrl} • Auto, Fiets & Lopen',
                  ),
                  trailing: const Icon(Icons.open_in_new_rounded, size: 18),
                  onTap: () => launchExternalUrl(
                    context,
                    IkRedMeConstants.orsCopyrightUrl,
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  dense: true,
                  title: const Text(
                    '© OpenStreetMap-bijdragers (offline kaart & noodlocaties)',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: const Text(
                    '${IkRedMeConstants.osmCopyrightUrl} • ODbL 1.0',
                  ),
                  trailing: const Icon(Icons.open_in_new_rounded, size: 18),
                  onTap: () => launchExternalUrl(
                    context,
                    IkRedMeConstants.osmCopyrightUrl,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Inhoud & Live Synchronisatie',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  if (manifest != null)
                    Text(
                      'Versie ${manifest.contentVersion} • '
                      '$ehboTopicCount EHBO • '
                      '$overlevenTopicCount Overleven • '
                      '${manifest.guides.length} gidsen • '
                      '${manifest.documents.length} PDF’s • '
                      '${library.places.length} NL locaties',
                      style: theme.textTheme.bodySmall,
                    ),
                  const SizedBox(height: 6),
                  Text(
                    'Gebruik de updateknop in de bovenbalk om kaarten, noodlocaties, radiozenders en KNMI-meldingen in één keer bij te werken.',
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          ExpansionTile(
            tilePadding: const EdgeInsets.symmetric(horizontal: 4),
            title: Text(
              'Geavanceerd: Externe opslag / USB-stick (optioneel)',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            children: [
              Text(
                'Standaard gebruikt ${IkRedMeConstants.appName} de volledig ingebouwde Nederlandse bibliotheek. '
                'Optioneel kun je hier een externe ${IkRedMeConstants.appName}-map of USB-stick koppelen.',
                style: theme.textTheme.bodySmall,
              ),
              if (_statusMessage != null) ...[
                const SizedBox(height: 8),
                Text(
                  _statusMessage!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _busy ? null : _connectStick,
                      icon: _busy
                          ? const IkRedMeButtonSpinner(size: 18)
                          : const Icon(Icons.folder_open_rounded),
                      label: Text(
                        _busy ? 'Externe map laden...' : 'Externe map kiezen',
                      ),
                    ),
                  ),
                  if (!storage.isDemo) ...[
                    const SizedBox(width: 8),
                    OutlinedButton(
                      onPressed: _busy ? null : _resetBuiltIn,
                      child: const Text('Reset'),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 8),
            ],
          ),
        ],
      ),
    );
  }
}
