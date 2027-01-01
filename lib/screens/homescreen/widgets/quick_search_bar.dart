import 'package:material_ui/material_ui.dart';

import '../../../utils/ui_helpers.dart';
import '../../searchscreen/search_screen.dart';

class QuickSearchBar extends StatelessWidget {
  const QuickSearchBar({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => pushIkRedMePage<void>(context, const SearchScreen()),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
          child: Row(
            children: [
              const Icon(Icons.search_rounded),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Zoek in Nederlandse noodplannen, EHBO, ziekenhuizen of rampenzenders...',
                  style: theme.textTheme.bodyMedium,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
