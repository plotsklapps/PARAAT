import 'package:material_ui/material_ui.dart';

import '../../state/ikredme_scope.dart';
import '../../utils/formatters.dart';
import '../../widgets/ikredme_hero_card.dart';
import '../../widgets/ikredme_inline_loading_banner.dart';
import '../../widgets/ikredme_page_container.dart';
import 'widgets/featured_news_card.dart';
import 'widgets/news_article_card.dart';

/// Eigen tabblad met de live NOS Binnenland-nieuwsfeed inclusief lokaal
/// gecachete nieuwsafbeeldingen en pull-to-refresh.
class NewsScreen extends StatelessWidget {
  const NewsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final live = IkRedMeScope.of(context).live;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final items = live.snapshot.govNews;
    final lastSynced = live.snapshot.lastSyncedAt;
    final isOffline = live.isOnline == false;

    final subtitle = lastSynced != null
        ? 'Actueel binnenlands nieuws (Publieke Omroep) • Bijgewerkt om ${formatHourMinute(lastSynced)}'
        : 'Actueel binnenlands nieuws van de NOS (Publieke Omroep)';

    return IkRedMePageContainer(
      child: RefreshIndicator(
        onRefresh: live.refresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 36),
          children: [
            IkRedMeHeroCard(
              icon: Icons.newspaper_rounded,
              title: 'NOS Nieuws (Binnenland)',
              subtitle: subtitle,
            ),
            if (live.isRefreshing) ...[
              const SizedBox(height: 12),
              const IkRedMeInlineLoadingBanner(
                message: 'NOS Binnenland-nieuws & afbeeldingen ophalen...',
              ),
            ],
            if (isOffline) ...[
              const SizedBox(height: 12),
              Card(
                color: scheme.errorContainer.withValues(alpha: 0.45),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      Icon(
                        Icons.wifi_off_rounded,
                        color: scheme.onErrorContainer,
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          items.isEmpty
                              ? 'Geen internetverbinding. Zodra er weer internet is worden de 20 nieuwste NOS-berichten opgehaald.'
                              : 'Offline modus — alle opgeslagen NOS-berichten en foto’s zijn volledig in-app leesbaar.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onErrorContainer,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: 14),
            if (items.isEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      const Icon(Icons.newspaper_rounded, size: 40),
                      const SizedBox(height: 10),
                      Text(
                        'Nog geen nieuwsberichten geladen',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Trek omlaag om te verversen of werk bij via Updates in het menu.',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              )
            else ...[
              FeaturedNewsCard(
                item: items.first,
                formattedDate: formatRssPubDate(items.first.publishedAt),
              ),
              const SizedBox(height: 12),
              for (final item in items.skip(1)) ...[
                NewsArticleCard(
                  item: item,
                  formattedDate: formatRssPubDate(item.publishedAt),
                ),
                const SizedBox(height: 10),
              ],
            ],
          ],
        ),
      ),
    );
  }
}
