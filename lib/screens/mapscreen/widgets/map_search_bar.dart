import 'package:material_ui/material_ui.dart';

import '../../../models/routing_models.dart';
import '../../../utils/ui_helpers.dart';
import '../../../widgets/ikredme_button_spinner.dart';

class MapSearchBar extends StatelessWidget {
  const MapSearchBar({
    super.key,
    required this.controller,
    required this.pickTarget,
    required this.onlinePdok,
    required this.searchingOnline,
    required this.hasQuery,
    required this.onChanged,
    required this.onClear,
  });

  final TextEditingController controller;
  final RoutePickTarget pickTarget;
  final bool onlinePdok;
  final bool searchingOnline;
  final bool hasQuery;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final hintText = pickTarget == RoutePickTarget.from
        ? 'Zoek startpunt A (of tik op de kaart)...'
        : (pickTarget == RoutePickTarget.to
              ? 'Zoek bestemming B (of tik op de kaart)...'
              : (onlinePdok
                    ? 'Zoek adres, postcode, stad of ziekenhuis (PDOK)...'
                    : 'Zoek stad of noodlocatie (offline)...'));

    return Card(
      margin: EdgeInsets.zero,
      elevation: 4,
      clipBehavior: Clip.antiAlias,
      child: TextField(
        controller: controller,
        textInputAction: TextInputAction.search,
        onTapOutside: dismissKeyboard,
        onChanged: onChanged,
        decoration: InputDecoration(
          hintText: hintText,
          prefixIcon: const Icon(Icons.search_rounded),
          suffixIcon: searchingOnline
              ? const Padding(
                  padding: EdgeInsets.all(14),
                  child: IkRedMeButtonSpinner(size: 18),
                )
              : (hasQuery
                    ? IconButton(
                        onPressed: onClear,
                        icon: const Icon(Icons.close_rounded),
                      )
                    : null),
          filled: false,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 14,
          ),
        ),
      ),
    );
  }
}
