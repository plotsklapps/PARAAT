import 'package:material_ui/material_ui.dart';

import '../../../data/nl_radio_stations.dart';
import '../../../models/radio_station.dart';

/// Dropdown voor alle 13 officiële regionale rampenzenders + uitklapbare
/// offline FM-frequentielijst per provincie en stad.
class RadioRegionalSection extends StatelessWidget {
  const RadioRegionalSection({
    super.key,
    required this.nationalLead,
    required this.regionalStations,
    required this.currentStation,
    required this.isFavorite,
    required this.onPlayStation,
    required this.onToggleFavorite,
  });

  final EmergencyRadioStation nationalLead;
  final List<EmergencyRadioStation> regionalStations;
  final EmergencyRadioStation currentStation;
  final bool Function(String stationId) isFavorite;
  final ValueChanged<EmergencyRadioStation> onPlayStation;
  final ValueChanged<EmergencyRadioStation> onToggleFavorite;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Alle regionale rampenzenders (per provincie)',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          key: ValueKey('reg_${currentStation.id}'),
          initialValue: regionalStations.any((r) => r.id == currentStation.id)
              ? currentStation.id
              : null,
          isExpanded: true,
          decoration: const InputDecoration(
            labelText: 'Kies een regionale rampenzender',
            prefixIcon: Icon(Icons.cell_tower_rounded),
          ),
          hint: const Text('Selecteer provincie / regionale omroep'),
          items: [
            for (final r in regionalStations)
              DropdownMenuItem(
                value: r.id,
                child: Text(
                  '${r.region} — ${r.name} (${r.frequencyBadge})',
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
          onChanged: (id) {
            if (id == null) return;
            final target = IkRedMeRadioStations.byId(id);
            if (target != null) onPlayStation(target);
          },
        ),
        const SizedBox(height: 20),
        Card(
          child: ExpansionTile(
            leading: const Icon(Icons.list_alt_rounded),
            title: const Text(
              'Offline FM-frequentielijst (per provincie & stad)',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            subtitle: const Text(
              'Altijd zonder internet beschikbaar voor je losse FM-noodradio',
            ),
            children: [
              for (final s in [nationalLead, ...regionalStations])
                ListTile(
                  dense: true,
                  leading: Icon(
                    currentStation.id == s.id
                        ? Icons.graphic_eq_rounded
                        : Icons.radio_rounded,
                    color: currentStation.id == s.id ? scheme.primary : null,
                  ),
                  title: Text(
                    '${s.name} (${s.region})',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text('${s.fmSummary}\n${s.cities}'),
                  isThreeLine: true,
                  trailing: IconButton(
                    tooltip: isFavorite(s.id)
                        ? 'Verwijderen uit favorieten'
                        : 'Toevoegen aan favorieten',
                    onPressed: () => onToggleFavorite(s),
                    icon: Icon(
                      isFavorite(s.id)
                          ? Icons.star_rounded
                          : Icons.star_outline_rounded,
                      color: isFavorite(s.id) ? scheme.secondary : null,
                    ),
                  ),
                  onTap: () => onPlayStation(s),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
