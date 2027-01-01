import 'package:material_ui/material_ui.dart';

import '../../../data/nl_radio_stations.dart';
import '../../../models/radio_station.dart';

/// Sectie met opgeslagen favoriete noodradiozenders (max. 6) inclusief
/// keuzemenu en snel-verwijderbare chips.
class RadioFavoritesSection extends StatelessWidget {
  const RadioFavoritesSection({
    super.key,
    required this.favorites,
    required this.currentStation,
    required this.onPlayStation,
    required this.onToggleFavorite,
  });

  final List<EmergencyRadioStation> favorites;
  final EmergencyRadioStation currentStation;
  final ValueChanged<EmergencyRadioStation> onPlayStation;
  final ValueChanged<EmergencyRadioStation> onToggleFavorite;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Favorieten (${favorites.length}/${IkRedMeRadioStations.maxFavorites})',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 8),
        if (favorites.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  const Icon(Icons.star_outline_rounded),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Nog geen favorieten opgeslagen. Tik op de ster bij '
                      'een zender om maximaal ${IkRedMeRadioStations.maxFavorites} '
                      'zenders snel bereikbaar te houden.',
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            ),
          )
        else ...[
          DropdownButtonFormField<String>(
            key: ValueKey('fav_${favorites.map((e) => e.id).join('_')}'),
            initialValue: favorites.any((f) => f.id == currentStation.id)
                ? currentStation.id
                : null,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Kies uit je favoriete zenders',
              prefixIcon: Icon(Icons.star_rounded),
            ),
            hint: const Text('Selecteer een favoriete zender'),
            items: [
              for (final fav in favorites)
                DropdownMenuItem(
                  value: fav.id,
                  child: Text(
                    '${fav.name} • ${fav.frequencyBadge}',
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
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final fav in favorites)
                InputChip(
                  avatar: const Icon(Icons.star_rounded, size: 16),
                  label: Text(fav.shortName),
                  selected: currentStation.id == fav.id,
                  onPressed: () => onPlayStation(fav),
                  onDeleted: () => onToggleFavorite(fav),
                  deleteButtonTooltipMessage: 'Verwijder uit favorieten',
                ),
            ],
          ),
        ],
      ],
    );
  }
}
