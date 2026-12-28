import 'package:material_ui/material_ui.dart';

import '../../app/app_state.dart';
import '../../core/models/paraat_models.dart';
import '../../core/widgets/paraat_common_widgets.dart';
import '../knowledge/offline_video_page.dart';
import '../knowledge/pdf_viewer_page.dart';
import 'guide_reader_page.dart';

class CategoryGuidesPage extends StatefulWidget {
  const CategoryGuidesPage({
    super.key,
    required this.category,
    this.secondaryCategory,
  });

  final ParaatCategory category;
  final ParaatCategory? secondaryCategory;

  @override
  State<CategoryGuidesPage> createState() => _CategoryGuidesPageState();
}

class _CategoryGuidesPageState extends State<CategoryGuidesPage> {
  String _selectedFilter = 'all';

  @override
  Widget build(BuildContext context) {
    final appState = ParaatScope.of(context);
    final manifest = appState.manifest;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final primaryCat = widget.category;
    final secondaryCat = widget.secondaryCategory;

    if (manifest == null) {
      return const Center(child: Text('Geen inhoud geladen.'));
    }

    final activeCategories = <ParaatCategory>[
      if (_selectedFilter == 'all' || _selectedFilter == primaryCat.id)
        primaryCat,
      if (secondaryCat != null &&
          (_selectedFilter == 'all' || _selectedFilter == secondaryCat.id))
        secondaryCat,
    ];

    final guides = [
      for (final c in activeCategories) ...manifest.guidesForCategory(c),
    ]..sort((a, b) => (b.urgent ? 1 : 0).compareTo(a.urgent ? 1 : 0));

    final docs = manifest.documents
        .where((d) => activeCategories.contains(d.category))
        .toList();
    final videos = manifest.videos
        .where((v) => activeCategories.contains(v.category))
        .toList();

    return ParaatPageContainer(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          ParaatHeroCard(
            accentColor: primaryCat.colorFor(scheme),
            icon: primaryCat.icon,
            title: secondaryCat == null
                ? primaryCat.label
                : '${primaryCat.label} & ${secondaryCat.label}',
            subtitle: secondaryCat == null ? primaryCat.subtitle : 'Officiële Nederlandse Denk vooruit-scenario’s & zelfredzaamheid',
          ),
          if (secondaryCat != null) ...[
            const SizedBox(height: 14),
            SegmentedButton<String>(
              segments: [
                const ButtonSegment(value: 'all', label: Text('Alles')),
                ButtonSegment(
                  value: primaryCat.id,
                  label: Text(primaryCat.label),
                ),
                ButtonSegment(
                  value: secondaryCat.id,
                  label: Text(secondaryCat.label),
                ),
              ],
              selected: {_selectedFilter},
              onSelectionChanged: (sel) {
                setState(() => _selectedFilter = sel.first);
              },
            ),
          ],
          const SizedBox(height: 18),
          Text(
            'Stappenplannen & Gidsen (${guides.length})',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
          for (final guide in guides) ...[
            _GuideListCard(guide: guide),
            const SizedBox(height: 10),
          ],
          if (docs.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              'PDF-handboeken',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 10),
            for (final doc in docs) ...[
              Card(
                child: ListTile(
                  leading: Icon(
                    Icons.picture_as_pdf_rounded,
                    color: scheme.error,
                    size: 30,
                  ),
                  title: Text(
                    doc.title,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text('${doc.summary} • ${doc.pages} pag.'),
                  trailing: const Icon(Icons.open_in_new_rounded),
                  onTap: () => pushParaatPage<void>(
                    context,
                    PdfViewerPage(document: doc),
                  ),
                ),
              ),
              const SizedBox(height: 10),
            ],
          ],
          if (videos.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              'Offline instructievideo’s',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 10),
            for (final video in videos) ...[
              Card(
                child: ListTile(
                  leading: Icon(
                    Icons.play_circle_fill_rounded,
                    color: scheme.primary,
                    size: 32,
                  ),
                  title: Text(
                    video.title,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text('${video.summary} • ${video.durationLabel}'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => pushParaatPage<void>(
                    context,
                    OfflineVideoPage(video: video),
                  ),
                ),
              ),
              const SizedBox(height: 10),
            ],
          ],
        ],
      ),
    );
  }
}

class _GuideListCard extends StatelessWidget {
  const _GuideListCard({required this.guide});

  final ParaatGuide guide;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final badgeColor = guide.urgent
        ? scheme.error
        : guide.category.colorFor(scheme);

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () =>
            pushParaatPage<void>(context, GuideReaderPage(guide: guide)),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: badgeColor.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  guide.urgent
                      ? Icons.priority_high_rounded
                      : guide.category.icon,
                  color: badgeColor,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            guide.title,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        if (guide.urgent)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: scheme.errorContainer,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              'SPOED',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: scheme.onErrorContainer,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      guide.summary,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${guide.readMinutes} min leestijd • '
                      '${guide.sourceName ?? 'Offline beschikbaar'}',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              const Icon(Icons.chevron_right_rounded),
            ],
          ),
        ),
      ),
    );
  }
}
