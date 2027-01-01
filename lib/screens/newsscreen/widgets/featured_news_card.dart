import 'package:material_ui/material_ui.dart';

import '../../../models/news_item.dart';
import '../../../services/media/news_image_cache.dart';
import '../../../utils/ui_helpers.dart';
import '../news_article_screen.dart';
import 'news_image_box.dart';
import 'news_meta_row.dart';

class FeaturedNewsCard extends StatelessWidget {
  const FeaturedNewsCard({
    super.key,
    required this.item,
    required this.formattedDate,
  });

  final GovNewsItem item;
  final String formattedDate;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final imageProvider = resolveNewsImageProvider(
      localImagePath: item.localImagePath,
      imageUrl: item.imageUrl,
    );

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => pushIkRedMePage<void>(
          context,
          NewsArticleScreen(item: item, formattedDate: formattedDate),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (imageProvider != null)
              AspectRatio(
                aspectRatio: 16 / 9,
                child: NewsImageBox(provider: imageProvider),
              ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          item.title,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                            height: 1.25,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Icon(Icons.chevron_right_rounded, size: 20),
                    ],
                  ),
                  if (item.summary.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      item.summary,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(height: 1.4),
                    ),
                  ],
                  const SizedBox(height: 8),
                  NewsMetaRow(
                    sourceLabel: item.sourceLabel,
                    formattedDate: formattedDate,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
