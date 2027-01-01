import 'package:material_ui/material_ui.dart';

import '../../../models/ikredme_handbook.dart';
import '../../../utils/ui_helpers.dart';
import '../handbook_category_screen.dart';

/// Hoofdstuk-kaart voor een categorie in een IkRedMe-handboek.
class HandbookCategoryCard extends StatelessWidget {
  const HandbookCategoryCard({super.key, required this.category});

  final HandbookCategory category;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final accent = category.accentColorFor(scheme);
    final critical = category.criticalCount;

    final subtitleParts = <String>[
      '${category.topics.length} onderwerpen',
      if (critical > 0) '$critical kritiek',
    ];

    return Card(
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: CircleAvatar(
          radius: 22,
          backgroundColor: accent.withValues(alpha: 0.16),
          foregroundColor: accent,
          child: Icon(category.icon),
        ),
        title: Text(
          category.name,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            subtitleParts.join(' • '),
            style: theme.textTheme.bodySmall,
          ),
        ),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: () => pushIkRedMePage<void>(
          context,
          HandbookCategoryScreen(category: category),
        ),
      ),
    );
  }
}
