import 'package:material_ui/material_ui.dart';

import '../../models/ehbo_handbook.dart';
import '../../widgets/paraat_hero_card.dart';
import '../../widgets/paraat_home_action_button.dart';
import '../../widgets/paraat_page_container.dart';
import 'widgets/ehbo_topic_card.dart';

/// Onderwerpenoverzicht voor één gekozen hoofdstuk uit het EHBO-noodhandboek.
class EhboCategoryScreen extends StatefulWidget {
  const EhboCategoryScreen({super.key, required this.category});

  final EhboCategory category;

  @override
  State<EhboCategoryScreen> createState() => _EhboCategoryScreenState();
}

class _EhboCategoryScreenState extends State<EhboCategoryScreen> {
  EhboUrgency? _urgencyFilter;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final category = widget.category;
    final accent = category.accentColorFor(scheme);

    final availableUrgencies = EhboUrgency.values
        .where((u) => category.topics.any((t) => t.urgency == u))
        .toList();

    final sortedTopics =
        category.topics
            .where((t) => _urgencyFilter == null || t.urgency == _urgencyFilter)
            .toList()
          ..sort((a, b) => a.urgency.rank.compareTo(b.urgency.rank));

    final critical = category.criticalCount;
    final subtitle = critical > 0
        ? '${category.topics.length} onderwerpen • $critical levensbedreigend / kritiek'
        : '${category.topics.length} eerste-hulponderwerpen';

    return Scaffold(
      appBar: AppBar(
        title: Text(category.name),
        actions: const [ParaatHomeActionButton(), SizedBox(width: 4)],
      ),
      body: ParaatPageContainer(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 36),
          children: [
            ParaatHeroCard(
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
              EhboTopicCard(topic: topic),
              const SizedBox(height: 10),
            ],
          ],
        ),
      ),
    );
  }
}
