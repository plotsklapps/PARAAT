import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/app_state.dart';
import '../../core/data/nl_provinces.dart';
import '../../core/models/paraat_models.dart';
import '../../core/services/live_gov_service.dart';
import '../guides/guide_reader_page.dart';
import '../search/global_search_page.dart';
import '../settings/stick_settings_sheet.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  Future<void> _openExternalUrl(BuildContext context, String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!launched && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Kon link niet openen: $url')),
      );
    }
  }

  Color _colorForLevel(KnmiAlertLevel level) {
    switch (level) {
      case KnmiAlertLevel.green:
        return const Color(0xFF2E7D32);
      case KnmiAlertLevel.yellow:
        return const Color(0xFFF9A825);
      case KnmiAlertLevel.orange:
        return const Color(0xFFEF6C00);
      case KnmiAlertLevel.red:
        return const Color(0xFFC62828);
    }
  }

  String _formatSyncTime(DateTime? dt) {
    if (dt == null) return 'Nog niet gesynchroniseerd';
    final h = dt.hour.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    return 'Bijgewerkt om $h:$m';
  }

  @override
  Widget build(BuildContext context) {
    final appState = ParaatScope.of(context);
    final manifest = appState.manifest;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    if (manifest == null) {
      return const Center(child: Text('Geen PARAAT-inhoud geladen.'));
    }

    final province = appState.selectedProvinceInfo;
    final provinceAlerts = appState.alertsForSelectedProvince;
    final allAlerts = appState.liveSnapshot.knmiAlerts;
    final highestLevel = provinceAlerts.isNotEmpty
        ? provinceAlerts.first.level
        : appState.liveSnapshot.highestLevel;
    final levelColor = _colorForLevel(highestLevel);

    final urgentGuides = manifest.guides.where((g) => g.urgent).toList();
    final checklistGuide = manifest.guides.cast<ParaatGuide?>().firstWhere(
          (g) => g?.id == 'nood-checklist',
          orElse: () => null,
        );

    final isOnline = appState.isOnline;

    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1024),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 36),
          children: [
            // Live KNMI & Online/Offline Status Card
            Card(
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
                              const Icon(Icons.thunderstorm_rounded,
                                  size: 16, color: Colors.white),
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
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: scheme.surfaceContainerHigh,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: scheme.outlineVariant),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                isOnline == false
                                    ? Icons.cloud_off_rounded
                                    : Icons.cloud_done_rounded,
                                size: 14,
                                color: isOnline == false
                                    ? scheme.error
                                    : Colors.greenAccent,
                              ),
                              const SizedBox(width: 5),
                              Text(
                                isOnline == false
                                    ? 'Offline modus'
                                    : (isOnline == true
                                        ? 'Online • Live'
                                        : 'Verbinden...'),
                                style: theme.textTheme.labelSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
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
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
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
                              : 'Alle ${manifest.guides.length} Nederlandse noodgidsen, jouw noodplan en de offline kaart van Nederland staan lokaal klaar op dit toestel.'),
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
                                color: _colorForLevel(alert.level)
                                    .withValues(alpha: 0.22),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: _colorForLevel(alert.level)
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
                          '${appState.liveSnapshot.knmiSourceName} • ${_formatSyncTime(appState.liveSnapshot.lastSyncedAt)}',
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
            ),

            const SizedBox(height: 14),

            // Snelle zoekbalk
            InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const GlobalSearchPage(),
                  ),
                );
              },
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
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
            ),

            const SizedBox(height: 18),

            // Jouw voorbereiding (Mijn Noodplan & Rampenzender)
            LayoutBuilder(
              builder: (context, constraints) {
                final wide = constraints.maxWidth >= 620;
                final planCard = Card(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => appState.selectNavIndex(1),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: scheme.primary.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(Icons.assignment_turned_in_rounded,
                                color: scheme.primary),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Mijn Noodplan • ${province.name}',
                                  style: theme.textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  '${province.broadcaster} (${province.frequencies.split(' • ').first})',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                                Text(
                                  '${appState.noodplan.filledStepsCount} van 5 onderdelen ingevuld',
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: scheme.primary,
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

                final checklistCard = Card(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: checklistGuide == null
                        ? null
                        : () {
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) =>
                                    GuideReaderPage(guide: checklistGuide),
                              ),
                            );
                          },
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: const Color(0xFF43A047)
                                  .withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(Icons.checklist_rounded,
                                color: Color(0xFF43A047)),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '72-uurs Noodpakket (Denk vooruit)',
                                  style: theme.textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  'Advies: ${appState.noodplan.recommendedWaterLiters}L water • €${appState.noodplan.recommendedCashEuros} contant',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                                Text(
                                  'Tik om af te vinken',
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: const Color(0xFF43A047),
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
                  children: [
                    planCard,
                    const SizedBox(height: 10),
                    checklistCard,
                  ],
                );
              },
            ),

            const SizedBox(height: 24),

            // Direct handelen (Spoed)
            Row(
              children: [
                Icon(Icons.emergency_rounded, color: scheme.error),
                const SizedBox(width: 8),
                Text(
                  'Direct handelen (Spoed)',
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            LayoutBuilder(
              builder: (context, constraints) {
                final columns = constraints.maxWidth >= 780
                    ? 3
                    : (constraints.maxWidth >= 480 ? 2 : 1);
                return GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: urgentGuides.length,
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: columns,
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                    mainAxisExtent: 104,
                  ),
                  itemBuilder: (context, index) {
                    final guide = urgentGuides[index];
                    return Card(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => GuideReaderPage(guide: guide),
                            ),
                          );
                        },
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Row(
                            children: [
                              Container(
                                width: 44,
                                height: 44,
                                decoration: BoxDecoration(
                                  color: guide.category.accentColor
                                      .withValues(alpha: 0.18),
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
                                      style:
                                          theme.textTheme.titleSmall?.copyWith(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      guide.summary,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style:
                                          theme.textTheme.bodySmall?.copyWith(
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
            ),

            const SizedBox(height: 26),

            // Officiële overheidswebsites (snelkoppelingen)
            Row(
              children: [
                Icon(Icons.public_rounded, color: scheme.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Officiële overheidswebsites (NL)',
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            LayoutBuilder(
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
                    mainAxisExtent: 102,
                  ),
                  itemBuilder: (context, index) {
                    final link = ParaatNetherlandsData.officialLinks[index];
                    return Card(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () => _openExternalUrl(context, link.url),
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
                                      style:
                                          theme.textTheme.titleSmall?.copyWith(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  const Icon(Icons.open_in_new_rounded,
                                      size: 16),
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
            ),

            if (appState.liveSnapshot.govNews.isNotEmpty) ...[
              const SizedBox(height: 26),
              Row(
                children: [
                  Icon(Icons.newspaper_rounded, color: scheme.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Actueel in Nederland (NOS Binnenland)',
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              for (final item in appState.liveSnapshot.govNews.take(4)) ...[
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
                    onTap: () => _openExternalUrl(context, item.url),
                  ),
                ),
                const SizedBox(height: 8),
              ],
            ],

            const SizedBox(height: 20),

            // Compacte App Store / Google Play onafhankelijkheidsdisclaimer
            Card(
              color: scheme.surfaceContainerLow,
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () => showStickSettingsSheet(context),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.info_outline_rounded,
                          size: 20, color: scheme.onSurfaceVariant),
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
            ),
          ],
        ),
      ),
    );
  }
}
