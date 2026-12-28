import 'package:material_ui/material_ui.dart';

import '../../../models/paraat_guide.dart';
import '../../../models/paraat_handbook.dart';
import '../../../utils/ui_helpers.dart';
import '../../guidesscreen/guide_reader_screen.dart';
import '../../handbookscreen/handbook_topic_screen.dart';

class UrgentGuidesGrid extends StatelessWidget {
  const UrgentGuidesGrid({
    super.key,
    this.handbookTopics = const [],
    required this.guides,
  });

  final List<HandbookTopic> handbookTopics;
  final List<ParaatGuide> guides;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final totalCount = handbookTopics.length + guides.length;

    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 780
            ? 3
            : (constraints.maxWidth >= 480 ? 2 : 1);
        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: totalCount,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            mainAxisExtent: 104,
          ),
          itemBuilder: (context, index) {
            if (index < handbookTopics.length) {
              final topic = handbookTopics[index];
              final color = topic.urgency.colorFor(scheme);
              return _UrgentGridTile(
                accentColor: color,
                icon: topic.urgency.icon,
                title: topic.title,
                subtitle: topic.exampleScenario.isNotEmpty
                    ? topic.exampleScenario
                    : topic.categoryName,
                onTap: () => pushParaatPage<void>(
                  context,
                  HandbookTopicScreen(topic: topic),
                ),
                theme: theme,
              );
            }

            final guide = guides[index - handbookTopics.length];
            final catColor = guide.category.colorFor(scheme);
            return _UrgentGridTile(
              accentColor: catColor,
              icon: guide.category.icon,
              title: guide.title,
              subtitle: guide.summary,
              onTap: () => pushParaatPage<void>(
                context,
                GuideReaderScreen(guide: guide),
              ),
              theme: theme,
            );
          },
        );
      },
    );
  }
}

class _UrgentGridTile extends StatelessWidget {
  const _UrgentGridTile({
    required this.accentColor,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    required this.theme,
  });

  final Color accentColor;
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: accentColor.withValues(alpha: 0.18),
                foregroundColor: accentColor,
                child: Icon(icon),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
