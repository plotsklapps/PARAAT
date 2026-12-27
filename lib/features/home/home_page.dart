import 'package:material_ui/material_ui.dart';

import '../../app/app_state.dart';
import '../../core/constants/app_constants.dart';
import '../../core/data/nl_provinces.dart';
import '../../core/models/paraat_models.dart';
import '../../core/services/live_gov_service.dart';
import '../../core/utils/external_launcher.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/paraat_common_widgets.dart';
import '../guides/guide_reader_page.dart';
import '../search/global_search_page.dart';
import '../settings/stick_settings_sheet.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final appState = ParaatScope.of(context);
    final manifest = appState.manifest;

    if (manifest == null) {
      return const Center(child: Text('Geen PARAAT-inhoud geladen.'));
    }

    final urgentGuides = manifest.guides.where((g) => g.urgent).toList();
    final checklistGuide = manifest.guideById('nood-checklist');

    return ParaatPageContainer(
      maxWidth: 1024,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 36),
        children: [
          _KnmiStatusCard(
            appState: appState,
            guideCount: manifest.guides.length,
          ),
          const SizedBox(height: 14),
          const _QuickSearchBar(),
          const SizedBox(height: 18),
          _PreparednessSection(
            appState: appState,
            checklistGuide: checklistGuide,
          ),
          const SizedBox(height: 24),
          ParaatSectionHeader(
            icon: Icons.emergency_rounded,
            iconColor: Theme.of(context).colorScheme.error,
            title: 'Direct handelen (Spoed)',
          ),
          const SizedBox(height: 12),
          _UrgentGuidesGrid(guides: urgentGuides),
          const SizedBox(height: 26),
          const ParaatSectionHeader(
            icon: Icons.public_rounded,
            title: 'Officiële overheidswebsites (NL)',
          ),
          const SizedBox(height: 10),
          const _OfficialLinksGrid(),
          if (appState.liveSnapshot.govNews.isNotEmpty) ...[
            const SizedBox(height: 26),
            const ParaatSectionHeader(
              icon: Icons.newspaper_rounded,
              title: 'Actueel in Nederland (NOS Binnenland)',
            ),
            const SizedBox(height: 10),
            _RecentNewsList(items: appState.liveSnapshot.govNews),
          ],
          const SizedBox(height: 20),
          const _DisclaimerCard(),
        ],
      ),
    );
  }
}

Color _colorForAlertLevel(KnmiAlertLevel level) {
  return switch (level) {
    KnmiAlertLevel.green => const Color(0xFF2E7D32),
    KnmiAlertLevel.yellow => const Color(0xFFF9A825),
    KnmiAlertLevel.orange => const Color(0xFFEF6C00),
    KnmiAlertLevel.red => const Color(0xFFC62828),
  };
}

class _KnmiStatusCard extends StatelessWidget {
  const _KnmiStatusCard({required this.appState, required this.guideCount});

  final ParaatAppState appState;
  final int guideCount;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final province = appState.selectedProvinceInfo;
    final provinceAlerts = appState.alertsForSelectedProvince;
    final allAlerts = appState.liveSnapshot.knmiAlerts;
    final highestLevel = provinceAlerts.isNotEmpty
        ? provinceAlerts.first.level
        : appState.liveSnapshot.highestLevel;
    final levelColor = _colorForAlertLevel(highestLevel);
    final isOnline = appState.isOnline;

    final syncText = appState.liveSnapshot.lastSyncedAt == null
        ? 'Nog niet gesynchroniseerd'
        : 'Bijgewerkt om ${formatHourMinute(appState.liveSnapshot.lastSyncedAt)}';

    return Card(
      color: levelColor.withValues(alpha: 0.14),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: levelColor.withValues(alpha: 0.55)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: levelColor,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.thunderstorm_rounded,
                        size: 16,
                        color: Colors.white,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'KNMI ${highestLevel.label.toUpperCase()}',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                OnlineStatusBadge(
                  isOnline: isOnline,
                  label: isOnline == false
                      ? 'Offline modus'
                      : (isOnline == true ? 'Online • Live' : 'Verbinden...'),
                ),
                const Spacer(),
                IconButton(
                  tooltip: 'KNMI & Rijksoverheid verversen',
                  onPressed: appState.isRefreshingLive
                      ? null
                      : appState.refreshLiveData,
                  icon: appState.isRefreshingLive
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.refresh_rounded),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              provinceAlerts.isEmpty && allAlerts.isEmpty
                  ? 'Geen actieve KNMI-weerwaarschuwingen in Nederland'
                  : (provinceAlerts.isNotEmpty
                        ? '${provinceAlerts.first.title} (${province.name})'
                        : 'Elders in Nederland: ${allAlerts.first.title}'),
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w800,
                height: 1.25,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              provinceAlerts.isNotEmpty
                  ? provinceAlerts.first.summary
                  : (allAlerts.isNotEmpty
                        ? 'In ${province.name} geldt geen waarschuwing. '
                              'Actief in ${allAlerts.length} gebied(en): '
                              '${allAlerts.take(5).map((a) => a.area).join(', ')}'
                              '${allAlerts.length > 5 ? ' e.a.' : ''}.'
                        : 'Alle $guideCount Nederlandse noodgidsen, jouw noodplan en de offline kaart van Nederland staan lokaal klaar op dit toestel.'),
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            if (allAlerts.isNotEmpty) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final alert in allAlerts.take(6))
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: _colorForAlertLevel(alert.level)
                            .withValues(alpha: 0.22),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: _colorForAlertLevel(alert.level)
                              .withValues(alpha: 0.55),
                        ),
                      ),
                      child: Text(
                        '${alert.area} • ${alert.level.label}',
                        style: theme.textTheme.labelSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 10),
            Wrap(
              spacing: 12,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  '${appState.liveSnapshot.knmiSourceName} • $syncText',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                if (appState.liveStatusNote != null)
                  Text(
                    appState.liveStatusNote!,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.error,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickSearchBar extends StatelessWidget {
  const _QuickSearchBar();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () => pushParaatPage<void>(context, const GlobalSearchPage()),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: scheme.outlineVariant),
        ),
        child: Row(
          children: [
            Icon(Icons.search_rounded, color: scheme.onSurfaceVariant),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Zoek in Nederlandse noodplannen, EHBO, ziekenhuizen of rampenzenders...',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PreparednessSection extends StatelessWidget {
  const _PreparednessSection({
    required this.appState,
    required this.checklistGuide,
  });

  final ParaatAppState appState;
  final ParaatGuide? checklistGuide;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final province = appState.selectedProvinceInfo;

    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 620;
        final planCard = _QuickActionCard(
          accentColor: scheme.primary,
          icon: Icons.assignment_turned_in_rounded,
          title: 'Mijn Noodplan • ${province.name}',
          subtitle:
              '${province.broadcaster} (${province.frequencies.split(' • ').first})',
          footnote:
              '${appState.noodplan.filledStepsCount} van 5 onderdelen ingevuld',
          onTap: () => appState.selectNavIndex(ParaatTab.noodplan.index),
        );

        final checklistCard = _QuickActionCard(
          accentColor: const Color(0xFF43A047),
          icon: Icons.checklist_rounded,
          title: '72-uurs Noodpakket (Denk vooruit)',
          subtitle:
              'Advies: ${appState.noodplan.recommendedWaterLiters}L water • €${appState.noodplan.recommendedCashEuros} contant',
          footnote: 'Tik om af te vinken',
          onTap: checklistGuide == null
              ? null
              : () => pushParaatPage<void>(
                  context,
                  GuideReaderPage(guide: checklistGuide!),
                ),
        );

        if (wide) {
          return Row(
            children: [
              Expanded(child: planCard),
              const SizedBox(width: 12),
              Expanded(child: checklistCard),
            ],
          );
        }
        return Column(
          children: [planCard, const SizedBox(height: 10), checklistCard],
        );
      },
    );
  }
}

class _QuickActionCard extends StatelessWidget {
  const _QuickActionCard({
    required this.accentColor,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.footnote,
    required this.onTap,
  });

  final Color accentColor;
  final IconData icon;
  final String title;
  final String subtitle;
  final String footnote;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: accentColor),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    Text(
                      footnote,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: accentColor,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded),
            ],
          ),
        ),
      ),
    );
  }
}

class _UrgentGuidesGrid extends StatelessWidget {
  const _UrgentGuidesGrid({required this.guides});

  final List<ParaatGuide> guides;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 780
            ? 3
            : (constraints.maxWidth >= 480 ? 2 : 1);
        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: guides.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            mainAxisExtent: 104,
          ),
          itemBuilder: (context, index) {
            final guide = guides[index];
            return Card(
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () => pushParaatPage<void>(
                  context,
                  GuideReaderPage(guide: guide),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: guide.category.accentColor.withValues(
                            alpha: 0.18,
                          ),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          guide.category.icon,
                          color: guide.category.accentColor,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              guide.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              guide.summary,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _OfficialLinksGrid extends StatelessWidget {
  const _OfficialLinksGrid();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 780
            ? 3
            : (constraints.maxWidth >= 480 ? 2 : 1);
        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: ParaatNetherlandsData.officialLinks.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            mainAxisExtent: 98,
          ),
          itemBuilder: (context, index) {
            final link = ParaatNetherlandsData.officialLinks[index];
            return Card(
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () => launchExternalUrl(context, link.url),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              link.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const Icon(Icons.open_in_new_rounded, size: 16),
                        ],
                      ),
                      const SizedBox(height: 5),
                      Text(
                        link.subtitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _RecentNewsList extends StatelessWidget {
  const _RecentNewsList({required this.items});

  final List<GovNewsItem> items;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (final item in items.take(4)) ...[
          Card(
            child: ListTile(
              title: Text(
                item.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: item.summary.isNotEmpty
                  ? Text(
                      item.summary,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    )
                  : null,
              trailing: const Icon(Icons.open_in_new_rounded, size: 18),
              onTap: () => launchExternalUrl(context, item.url),
            ),
          ),
          const SizedBox(height: 8),
        ],
      ],
    );
  }
}

class _DisclaimerCard extends StatelessWidget {
  const _DisclaimerCard();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Card(
      color: scheme.surfaceContainerLow,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => showStickSettingsSheet(context),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.info_outline_rounded,
                size: 20,
                color: scheme.onSurfaceVariant,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Onafhankelijke app (geen officiële overheidsapp). '
                  'Gebaseerd op openbare informatie van Rijksoverheid.nl, '
                  'Denk vooruit en KNMI (CC0 1.0). Tik voor bronvermelding & disclaimer.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
