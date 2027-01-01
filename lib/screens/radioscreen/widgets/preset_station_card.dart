import 'package:material_ui/material_ui.dart';

import '../../../models/radio_station.dart';
import '../../../widgets/ikredme_button_spinner.dart';

class PresetStationCard extends StatelessWidget {
  const PresetStationCard({
    super.key,
    required this.station,
    required this.badge,
    required this.isSelected,
    required this.isPlaying,
    required this.isConnecting,
    required this.isFavorite,
    required this.highlightPrimary,
    required this.onTap,
    required this.onToggleFavorite,
  });

  final EmergencyRadioStation station;
  final String badge;
  final bool isSelected;
  final bool isPlaying;
  final bool isConnecting;
  final bool isFavorite;
  final bool highlightPrimary;
  final VoidCallback onTap;
  final VoidCallback onToggleFavorite;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final Color? bgColor = isSelected
        ? scheme.primaryContainer
        : (highlightPrimary
              ? scheme.secondaryContainer.withValues(alpha: 0.65)
              : null);
    final Color? fgColor = isSelected ? scheme.onPrimaryContainer : null;

    return ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 152, maxWidth: 220),
      child: Card.outlined(
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        color: bgColor,
        shape: isSelected
            ? RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(color: scheme.primary, width: 1.5),
              )
            : null,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (isConnecting)
                  IkRedMeButtonSpinner(size: 16, color: fgColor)
                else
                  Icon(
                    isPlaying
                        ? Icons.graphic_eq_rounded
                        : (highlightPrimary
                              ? Icons.cell_tower_rounded
                              : Icons.radio_rounded),
                    size: 18,
                    color: isSelected ? scheme.primary : fgColor,
                  ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        station.shortName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: fgColor,
                        ),
                      ),
                      Text(
                        badge,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: fgColor,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 28,
                    minHeight: 28,
                  ),
                  tooltip: isFavorite
                      ? 'Verwijderen uit favorieten'
                      : 'Opslaan in favorieten',
                  onPressed: onToggleFavorite,
                  icon: Icon(
                    isFavorite
                        ? Icons.star_rounded
                        : Icons.star_outline_rounded,
                    size: 18,
                    color: isFavorite ? scheme.secondary : fgColor,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
