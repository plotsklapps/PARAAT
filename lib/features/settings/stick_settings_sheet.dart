import 'package:material_ui/material_ui.dart';

import '../../app/app_state.dart';
import '../../core/constants/app_constants.dart';
import '../../core/data/nl_provinces.dart';
import '../../core/utils/external_launcher.dart';

Future<void> showStickSettingsSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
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
    final appState = ParaatScope.of(context);
    final error = await appState.connectExternalStick();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _statusMessage = error ?? 'Externe PARAAT-map of USB-stick gekoppeld.';
    });
  }

  Future<void> _resetBuiltIn() async {
    setState(() {
      _busy = true;
      _statusMessage = null;
    });
    await ParaatScope.of(context).useBuiltInLibrary();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _statusMessage =
          'Teruggeschakeld naar de ingebouwde Nederlandse bibliotheek.';
    });
  }

  @override
  Widget build(BuildContext context) {
    final appState = ParaatScope.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final manifest = appState.manifest;
    final storage = appState.storage;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.shield_rounded, color: scheme.primary, size: 28),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Over PARAAT Nederland & Bronnen',
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Card(
                color: scheme.errorContainer.withValues(alpha: 0.28),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(color: scheme.error.withValues(alpha: 0.5)),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.gavel_rounded,
                            size: 18,
                            color: scheme.error,
                          ),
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
                        ParaatNetherlandsData.appStoreDisclaimer,
                        style: theme.textTheme.bodySmall?.copyWith(
                          height: 1.45,
                        ),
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
                      i < ParaatNetherlandsData.officialLinks.length;
                      i++
                    ) ...[
                      Builder(
                        builder: (context) {
                          final link = ParaatNetherlandsData.officialLinks[i];
                          return ListTile(
                            dense: true,
                            title: Text(
                              link.title,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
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
                      if (i < ParaatNetherlandsData.officialLinks.length - 1)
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
                        '${ParaatConstants.pdokCopyrightUrl} • CC-BY 4.0',
                      ),
                      trailing: const Icon(Icons.open_in_new_rounded, size: 18),
                      onTap: () => launchExternalUrl(
                        context,
                        ParaatConstants.pdokCopyrightUrl,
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
                        '${ParaatConstants.orsCopyrightUrl} • Auto, Fiets & Lopen',
                      ),
                      trailing: const Icon(Icons.open_in_new_rounded, size: 18),
                      onTap: () => launchExternalUrl(
                        context,
                        ParaatConstants.orsCopyrightUrl,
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
                        '${ParaatConstants.osmCopyrightUrl} • ODbL 1.0',
                      ),
                      trailing: const Icon(Icons.open_in_new_rounded, size: 18),
                      onTap: () => launchExternalUrl(
                        context,
                        ParaatConstants.osmCopyrightUrl,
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
                          '${manifest.guides.length} NL noodgidsen • '
                          '${manifest.documents.length} PDF’s • '
                          '${appState.places.length} NL steden & ziekenhuizen',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: appState.isRefreshingLive
                              ? null
                              : appState.refreshLiveData,
                          icon: const Icon(Icons.sync_rounded),
                          label: const Text(
                            'KNMI & Rijksoverheid nu verversen',
                          ),
                        ),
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
                    color: scheme.onSurfaceVariant,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                children: [
                  Text(
                    'Standaard gebruikt PARAAT de volledig ingebouwde Nederlandse bibliotheek. '
                    'Optioneel kun je hier een externe PARAAT-map of USB-stick koppelen.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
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
                          icon: const Icon(Icons.folder_open_rounded),
                          label: const Text('Externe map kiezen'),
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
        ),
      ),
    );
  }
}
