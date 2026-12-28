import 'package:material_ui/material_ui.dart';

import '../../../models/paraat_guide.dart';
import '../../../utils/ui_helpers.dart';
import '../guide_reader_screen.dart';

class GuideListCard extends StatelessWidget {
  const GuideListCard({super.key, required this.guide});

  final ParaatGuide guide;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final badgeColor = guide.urgent
        ? scheme.error
        : guide.category.colorFor(scheme);

    return Card(
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 10,
        ),
        onTap: () =>
            pushParaatPage<void>(context, GuideReaderScreen(guide: guide)),
        leading: CircleAvatar(
          radius: 22,
          backgroundColor: badgeColor.withValues(alpha: 0.16),
          foregroundColor: badgeColor,
          child: Icon(
            guide.urgent ? Icons.priority_high_rounded : guide.category.icon,
          ),
        ),
        title: Row(
          children: [
            Expanded(
              child: Text(
                guide.title,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            if (guide.urgent) ...[
              const SizedBox(width: 8),
              Chip(
                visualDensity: VisualDensity.compact,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                color: WidgetStatePropertyAll(scheme.errorContainer),
                label: Text(
                  'SPOED',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onErrorContainer,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ],
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(guide.summary, style: theme.textTheme.bodyMedium),
              const SizedBox(height: 6),
              Text(
                '${guide.readMinutes} min leestijd • '
                '${guide.sourceName ?? 'Offline beschikbaar'}',
                style: theme.textTheme.labelSmall,
              ),
            ],
          ),
        ),
        trailing: const Icon(Icons.chevron_right_rounded),
      ),
    );
  }
}
