import 'package:material_ui/material_ui.dart';

import '../../../models/ikredme_place.dart';

class SelectedPlaceCard extends StatelessWidget {
  const SelectedPlaceCard({
    super.key,
    required this.place,
    required this.onCalculateDistance,
    required this.onClose,
  });

  final IkRedMePlace place;
  final VoidCallback onCalculateDistance;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      elevation: 4,
      child: ListTile(
        leading: Icon(
          place.kindIcon,
          color: place.kindColorFor(scheme),
          size: 30,
        ),
        title: Text(
          place.name,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
          '${place.subtitle} • '
          '${place.lat.toStringAsFixed(4)}, ${place.lng.toStringAsFixed(4)}',
        ),
        trailing: Wrap(
          spacing: 4,
          children: [
            FilledButton.icon(
              onPressed: onCalculateDistance,
              icon: const Icon(Icons.route_rounded, size: 18),
              label: const Text('Route'),
            ),
            IconButton(
              onPressed: onClose,
              icon: const Icon(Icons.close_rounded),
            ),
          ],
        ),
      ),
    );
  }
}
