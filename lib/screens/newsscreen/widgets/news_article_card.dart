import 'package:material_ui/material_ui.dart';

import '../../../models/news_item.dart';
import '../../../services/media/news_image_cache.dart';
import '../../../utils/ui_helpers.dart';
import '../news_article_screen.dart';
import 'news_image_box.dart';
import 'news_meta_row.dart';

class NewsArticleCard extends StatelessWidget {
  const NewsArticleCard({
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
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (imageProvider != null) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: SizedBox(
                    width: 104,
                    height: 78,
                    child: NewsImageBox(provider: imageProvider),
                  ),
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            item.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                              height: 1.25,
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        const Icon(Icons.chevron_right_rounded, size: 18),
                      ],
                    ),
                    if (item.summary.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        item.summary,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          height: 1.35,
                        ),
                      ),
                    ],
                    const SizedBox(height: 6),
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
      ),
    );
  }
}
