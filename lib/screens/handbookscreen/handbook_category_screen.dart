import 'package:material_ui/material_ui.dart';

import '../../models/ikredme_handbook.dart';
import '../../widgets/ikredme_hero_card.dart';
import '../../widgets/ikredme_home_action_button.dart';
import '../../widgets/ikredme_page_container.dart';
import 'widgets/handbook_topic_card.dart';

/// Onderwerpenoverzicht voor één gekozen hoofdstuk uit een IkRedMe-handboek.
class HandbookCategoryScreen extends StatefulWidget {
  const HandbookCategoryScreen({super.key, required this.category});

  final HandbookCategory category;

  @override
  State<HandbookCategoryScreen> createState() => _HandbookCategoryScreenState();
}

class _HandbookCategoryScreenState extends State<HandbookCategoryScreen> {
  HandbookUrgency? _urgencyFilter;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final category = widget.category;
    final accent = category.accentColorFor(scheme);

    final availableUrgencies = HandbookUrgency.values
        .where((u) => category.topics.any((t) => t.urgency == u))
        .toList();

    final sortedTopics =
        category.topics
            .where((t) => _urgencyFilter == null || t.urgency == _urgencyFilter)
            .toList()
          ..sort((a, b) => a.urgency.rank.compareTo(b.urgency.rank));

    final critical = category.criticalCount;
    final subtitle = critical > 0
        ? '${category.topics.length} onderwerpen • $critical kritiek'
        : '${category.topics.length} onderwerpen';

    return Scaffold(
      appBar: AppBar(
        title: Text(category.name),
        actions: const [IkRedMeHomeActionButton(), SizedBox(width: 4)],
      ),
      body: IkRedMePageContainer(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 36),
          children: [
            IkRedMeHeroCard(
              accentColor: accent,
              icon: category.icon,
              title: category.name,
              subtitle: subtitle,
            ),
            if (availableUrgencies.length > 1) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  FilterChip(
                    selected: _urgencyFilter == null,
                    label: Text('Alle (${category.topics.length})'),
                    onSelected: (_) => setState(() => _urgencyFilter = null),
                  ),
                  for (final u in availableUrgencies)
                    FilterChip(
                      selected: _urgencyFilter == u,
                      avatar: Icon(
                        u.icon,
                        size: 16,
                        color: _urgencyFilter == u ? null : u.colorFor(scheme),
                      ),
                      label: Text(u.label),
                      onSelected: (_) => setState(
                        () => _urgencyFilter = _urgencyFilter == u ? null : u,
                      ),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 14),
            for (final topic in sortedTopics) ...[
              HandbookTopicCard(topic: topic),
              const SizedBox(height: 10),
            ],
          ],
        ),
      ),
    );
  }
}
