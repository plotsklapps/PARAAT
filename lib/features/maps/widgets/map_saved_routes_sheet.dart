import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../app/app_state.dart';
import '../../../core/models/routing_models.dart';

/// Dialoog waarin de gebruiker een naam kiest om de actieve route offline op te slaan.
/// Beheert zijn eigen `TextEditingController` zodat deze veilig na de sluitanimatie wordt opgeruimd.
Future<String?> showSaveRouteNameDialog(
  BuildContext context, {
  required ParaatRouteResult route,
}) {
  return showDialog<String>(
    context: context,
    builder: (context) => _SaveRouteNameDialog(route: route),
  );
}

class _SaveRouteNameDialog extends StatefulWidget {
  const _SaveRouteNameDialog({required this.route});

  final ParaatRouteResult route;

  @override
  State<_SaveRouteNameDialog> createState() => _SaveRouteNameDialogState();
}

class _SaveRouteNameDialogState extends State<_SaveRouteNameDialog> {
  late final TextEditingController _nameCtrl;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(
      text: '${widget.route.fromLabel} → ${widget.route.toLabel}',
    );
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final route = widget.route;
    return AlertDialog(
      title: const Text('Noodroute opslaan voor offline'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${route.mode.label} • ${route.distanceLabel} • ${route.durationLabel}',
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _nameCtrl,
            autofocus: true,
            decoration: const InputDecoration(
              labelText: 'Naam van deze route',
              hintText: 'Bijv. Thuis → Verzamelpunt',
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Annuleren'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_nameCtrl.text.trim()),
          child: const Text('Opslaan'),
        ),
      ],
    );
  }
}

/// BottomSheet met alle lokaal opgeslagen noodroutes.
Future<void> showSavedRoutesSheet(
  BuildContext context, {
  required ValueChanged<ParaatRouteResult> onSelectRoute,
}) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (sheetCtx) {
      final appState = ParaatScope.of(sheetCtx);
      final routes = appState.savedRoutes;
      final theme = Theme.of(sheetCtx);
      final scheme = theme.colorScheme;

      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Opgeslagen offline noodroutes (${routes.length})',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              if (routes.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Text(
                    'Je hebt nog geen routes opgeslagen. Bereken eerst een A→B route '
                    '(Auto, Fiets of Lopen) en tik op “Opslaan voor offline” zodat je '
                    'route zonder internet altijd klaarstaat.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                )
              else
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: routes.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final item = routes[index];
                      final r = item.route;
                      return Card(
                        child: ListTile(
                          leading: Icon(r.mode.icon, color: scheme.primary),
                          title: Text(
                            item.name,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          subtitle: Text(
                            '${r.mode.label} • ${r.distanceLabel} • ${r.durationLabel}'
                            '${r.isOfflineDirectEstimate ? ' (hemelsbreed)' : ' (OSM-wegen)'}',
                          ),
                          trailing: IconButton(
                            tooltip: 'Verwijderen',
                            onPressed: () {
                              unawaited(appState.deleteOfflineRoute(item.id));
                              Navigator.of(sheetCtx).pop();
                            },
                            icon: const Icon(Icons.delete_outline_rounded),
                          ),
                          onTap: () {
                            Navigator.of(sheetCtx).pop();
                            onSelectRoute(r);
                          },
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      );
    },
  );
}
