import 'package:material_ui/material_ui.dart';

import '../../../models/ikredme_place.dart';

class MapSearchResultsCard extends StatelessWidget {
  const MapSearchResultsCard({
    super.key,
    required this.hits,
    required this.onSelectPlace,
  });

  final List<IkRedMePlace> hits;
  final ValueChanged<IkRedMePlace> onSelectPlace;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      margin: EdgeInsets.zero,
      elevation: 6,
      clipBehavior: Clip.antiAlias,
      child: ListView.separated(
        shrinkWrap: true,
        padding: EdgeInsets.zero,
        itemCount: hits.length,
        separatorBuilder: (_, _) => const Divider(height: 1),
        itemBuilder: (context, index) {
          final place = hits[index];
          return ListTile(
            dense: true,
            leading: Icon(place.kindIcon, color: place.kindColorFor(scheme)),
            title: Text(
              place.name,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            subtitle: Text(place.subtitle),
            onTap: () => onSelectPlace(place),
          );
        },
      ),
    );
  }
}
