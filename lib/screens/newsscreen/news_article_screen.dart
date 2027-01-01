import 'package:material_ui/material_ui.dart';

import '../../models/news_item.dart';
import '../../services/media/news_image_cache.dart';
import '../../utils/external_launcher.dart';
import '../../widgets/ikredme_button_spinner.dart';
import '../../widgets/ikredme_home_action_button.dart';
import '../../widgets/ikredme_page_container.dart';
import 'widgets/structured_article_body.dart';

/// Volledige in-app nieuwslezer voor een NOS-artikel (inclusief lokaal
/// gecachete foto, alinea's, tussenkopjes en tekstschaling — volledig offline leesbaar).
class NewsArticleScreen extends StatefulWidget {
  const NewsArticleScreen({
    super.key,
    required this.item,
    required this.formattedDate,
  });

  final GovNewsItem item;
  final String formattedDate;

  @override
  State<NewsArticleScreen> createState() => _NewsArticleScreenState();
}

class _NewsArticleScreenState extends State<NewsArticleScreen> {
  double _textScale = 1.0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final item = widget.item;
    final imageProvider = resolveNewsImageProvider(
      localImagePath: item.localImagePath,
      imageUrl: item.imageUrl,
    );

    final bodyStyle = theme.textTheme.bodyLarge?.copyWith(
      fontSize: (theme.textTheme.bodyLarge?.fontSize ?? 16) * _textScale,
      height: 1.55,
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('NOS Nieuws'),
        actions: [
          IconButton(
            tooltip: 'Tekst kleiner',
            onPressed: _textScale > 0.85
                ? () => setState(() => _textScale -= 0.1)
                : null,
            icon: const Icon(Icons.text_decrease_rounded),
          ),
          IconButton(
            tooltip: 'Tekst groter',
            onPressed: _textScale < 1.5
                ? () => setState(() => _textScale += 0.1)
                : null,
            icon: const Icon(Icons.text_increase_rounded),
          ),
          const IkRedMeHomeActionButton(),
          const SizedBox(width: 4),
        ],
      ),
      body: IkRedMePageContainer(
        maxWidth: 820,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
          children: [
            if (imageProvider != null) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: AspectRatio(
                  aspectRatio: 16 / 9,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainerHighest,
                    ),
                    child: Image(
                      image: imageProvider,
                      fit: BoxFit.cover,
                      frameBuilder:
                          (context, child, frame, wasSynchronouslyLoaded) {
                            if (wasSynchronouslyLoaded || frame != null) {
                              return child;
                            }
                            return const Center(
                              child: IkRedMeButtonSpinner(size: 22),
                            );
                          },
                      errorBuilder: (_, _, _) => const Center(
                        child: Icon(
                          Icons.image_not_supported_outlined,
                          size: 32,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
            ],
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Chip(
                  avatar: Icon(
                    Icons.public_rounded,
                    size: 16,
                    color: scheme.primary,
                  ),
                  label: Text(item.sourceLabel),
                ),
                if (widget.formattedDate.isNotEmpty)
                  Chip(
                    avatar: const Icon(Icons.schedule_rounded, size: 16),
                    label: Text(widget.formattedDate),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              item.title,
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w900,
                height: 1.2,
              ),
            ),
            const SizedBox(height: 16),
            StructuredArticleBody(
              markdownBody: item.readableBody,
              textScale: _textScale,
              bodyStyle: bodyStyle,
            ),
            const SizedBox(height: 20),
            const Divider(),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () => launchExternalUrl(context, item.url),
              icon: const Icon(Icons.open_in_new_rounded, size: 18),
              label: const Text('Bekijk origineel bericht op NOS.nl'),
            ),
          ],
        ),
      ),
    );
  }
}
