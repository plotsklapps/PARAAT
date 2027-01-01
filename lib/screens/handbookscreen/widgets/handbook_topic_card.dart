import 'package:material_ui/material_ui.dart';

import '../../../models/ikredme_handbook.dart';
import '../../../utils/ui_helpers.dart';
import '../handbook_topic_screen.dart';
import 'handbook_urgency_chip.dart';

/// Lijstkaart voor één onderwerp uit een IkRedMe-handboek.
class HandbookTopicCard extends StatelessWidget {
  const HandbookTopicCard({
    super.key,
    required this.topic,
    this.showCategory = false,
  });

  final HandbookTopic topic;
  final bool showCategory;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final urgencyColor = topic.urgency.colorFor(scheme);

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () =>
            pushIkRedMePage<void>(context, HandbookTopicScreen(topic: topic)),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CircleAvatar(
                    radius: 18,
                    backgroundColor: urgencyColor.withValues(alpha: 0.16),
                    foregroundColor: urgencyColor,
                    child: Icon(topic.urgency.icon, size: 18),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          topic.title,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (showCategory) ...[
                          const SizedBox(height: 2),
                          Text(
                            topic.categoryName,
                            style: theme.textTheme.labelSmall,
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Icon(Icons.chevron_right_rounded),
                ],
              ),
              if (topic.exampleScenario.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  topic.exampleScenario,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall,
                ),
              ],
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  HandbookUrgencyChip(urgency: topic.urgency),
                  Chip(
                    visualDensity: VisualDensity.compact,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    label: Text(
                      '${topic.doThis.length} stappen',
                      style: theme.textTheme.labelSmall,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
