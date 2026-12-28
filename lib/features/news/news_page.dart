import 'package:material_ui/material_ui.dart';

import '../../app/app_state.dart';
import '../../core/services/live_gov_service.dart';
import '../../core/utils/external_launcher.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/paraat_common_widgets.dart';

/// Eigen tabblad met de live NOS Binnenland-nieuwsfeed (met offline cache en
/// pull-to-refresh).
class NewsPage extends StatelessWidget {
  const NewsPage({super.key});

  String _formatPubDate(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return '';
    final iso = DateTime.tryParse(trimmed);
    if (iso != null) return formatDutchDateTimeShort(iso);

    // RFC-822 formaat zoals "Mon, 28 Dec 2026 14:35:00 +0100"
    final match = RegExp(
      r'(\d{1,2})\s+([A-Za-z]{3})\s+(\d{4})\s+(\d{2}):(\d{2})',
    ).firstMatch(trimmed);
    if (match == null) return trimmed;

    const months = <String, String>{
      'jan': '01',
      'feb': '02',
      'mar': '03',
      'apr': '04',
      'may': '05',
      'jun': '06',
      'jul': '07',
      'aug': '08',
      'sep': '09',
      'oct': '10',
      'nov': '11',
      'dec': '12',
    };
    final day = match.group(1)!.padLeft(2, '0');
    final month = months[match.group(2)!.toLowerCase()];
    if (month == null) return trimmed;
    final hour = match.group(4)!;
    final minute = match.group(5)!;
    return '$day-$month $hour:$minute';
  }

  @override
  Widget build(BuildContext context) {
    final appState = ParaatScope.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final items = appState.liveSnapshot.govNews;
    final lastSynced = appState.liveSnapshot.lastSyncedAt;
    final isOffline = appState.isOnline == false;

    final subtitle = lastSynced != null
        ? 'Actueel binnenlands nieuws (Publieke Omroep) • Bijgewerkt om ${formatHourMinute(lastSynced)}'
        : 'Actueel binnenlands nieuws van de NOS (Publieke Omroep)';

    return ParaatPageContainer(
      child: RefreshIndicator(
        onRefresh: appState.refreshLiveData,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 36),
          children: [
            ParaatHeroCard(
              icon: Icons.newspaper_rounded,
              title: 'NOS Nieuws (Binnenland)',
              subtitle: subtitle,
            ),
            if (appState.isRefreshingLive) ...[
              const SizedBox(height: 12),
              const ParaatInlineLoadingBanner(
                message: 'NOS Binnenland-nieuws ophalen...',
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
                              ? 'Geen internetverbinding. Zodra er weer internet is worden de nieuwste NOS-berichten opgehaald.'
                              : 'Offline modus — je bekijkt de laatst opgeslagen NOS-berichten.',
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
                      Icon(
                        Icons.newspaper_rounded,
                        size: 40,
                        color: scheme.onSurfaceVariant,
                      ),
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
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else
              for (final item in items) ...[
                _NewsArticleCard(
                  item: item,
                  formattedDate: _formatPubDate(item.publishedAt),
                ),
                const SizedBox(height: 10),
              ],
          ],
        ),
      ),
    );
  }
}

class _NewsArticleCard extends StatelessWidget {
  const _NewsArticleCard({required this.item, required this.formattedDate});

  final GovNewsItem item;
  final String formattedDate;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => launchExternalUrl(context, item.url),
        child: Padding(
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
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        height: 1.25,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(
                    Icons.open_in_new_rounded,
                    size: 18,
                    color: scheme.onSurfaceVariant,
                  ),
                ],
              ),
              if (item.summary.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  item.summary,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    height: 1.4,
                  ),
                ),
              ],
              const SizedBox(height: 8),
              Row(
                children: [
                  Icon(Icons.public_rounded, size: 13, color: scheme.primary),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      formattedDate.isNotEmpty
                          ? '${item.sourceLabel} • $formattedDate'
                          : item.sourceLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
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
