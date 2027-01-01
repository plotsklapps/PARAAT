import 'package:material_ui/material_ui.dart';

import '../../../models/ikredme_guide.dart';
import '../../../models/ikredme_handbook.dart';
import '../../../utils/ui_helpers.dart';
import '../../guidesscreen/guide_reader_screen.dart';
import '../../handbookscreen/handbook_topic_screen.dart';
import 'urgent_grid_tile.dart';

class UrgentGuidesGrid extends StatelessWidget {
  const UrgentGuidesGrid({
    super.key,
    this.handbookTopics = const [],
    required this.guides,
  });

  final List<HandbookTopic> handbookTopics;
  final List<IkRedMeGuide> guides;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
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
              return UrgentGridTile(
                accentColor: color,
                icon: topic.urgency.icon,
                title: topic.title,
                subtitle: topic.exampleScenario.isNotEmpty
                    ? topic.exampleScenario
                    : topic.categoryName,
                onTap: () => pushIkRedMePage<void>(
                  context,
                  HandbookTopicScreen(topic: topic),
                ),
              );
            }

            final guide = guides[index - handbookTopics.length];
            final catColor = guide.category.colorFor(scheme);
            return UrgentGridTile(
              accentColor: catColor,
              icon: guide.category.icon,
              title: guide.title,
              subtitle: guide.summary,
              onTap: () => pushIkRedMePage<void>(
                context,
                GuideReaderScreen(guide: guide),
              ),
            );
          },
        );
      },
    );
  }
}
