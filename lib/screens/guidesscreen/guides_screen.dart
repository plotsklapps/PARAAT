import 'package:material_ui/material_ui.dart';

import '../../models/paraat_category.dart';
import '../../state/paraat_scope.dart';
import '../../utils/ui_helpers.dart';
import '../../widgets/paraat_hero_card.dart';
import '../../widgets/paraat_page_container.dart';
import '../knowledgescreen/pdf_viewer_screen.dart';
import '../knowledgescreen/video_screen.dart';
import 'widgets/guide_list_card.dart';

class GuidesScreen extends StatefulWidget {
  const GuidesScreen({
    super.key,
    required this.category,
    this.secondaryCategory,
  });

  final ParaatCategory category;
  final ParaatCategory? secondaryCategory;

  @override
  State<GuidesScreen> createState() => _GuidesScreenState();
}

class _GuidesScreenState extends State<GuidesScreen> {
  String _selectedFilter = 'all';

  @override
  Widget build(BuildContext context) {
    final appState = ParaatScope.of(context);
    final manifest = appState.library.manifest;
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
            GuideListCard(guide: guide),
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
                    PdfViewerScreen(document: doc),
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
                  onTap: () =>
                      pushParaatPage<void>(context, VideoScreen(video: video)),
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
