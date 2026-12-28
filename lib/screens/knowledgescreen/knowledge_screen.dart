import 'package:material_ui/material_ui.dart';

import '../../models/paraat_category.dart';
import '../../state/paraat_scope.dart';
import '../../widgets/paraat_hero_card.dart';
import '../../widgets/paraat_page_container.dart';
import '../guidesscreen/guide_reader_screen.dart';
import 'pdf_viewer_screen.dart';
import 'video_screen.dart';

enum _KnowledgeFilter { all, articles, pdfs, videos }

class KnowledgeScreen extends StatefulWidget {
  const KnowledgeScreen({super.key});

  @override
  State<KnowledgeScreen> createState() => _KnowledgeScreenState();
}

class _KnowledgeScreenState extends State<KnowledgeScreen> {
  _KnowledgeFilter _filter = _KnowledgeFilter.all;

  @override
  Widget build(BuildContext context) {
    final appState = ParaatScope.of(context);
    final manifest = appState.library.manifest;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    if (manifest == null) {
      return const Center(child: Text('Geen kennisbank geladen.'));
    }

    final kbArticles = manifest.guidesForCategory(ParaatCategory.kennisbank);
    final docs = manifest.documents;
    final videos = manifest.videos;

    return ParaatPageContainer(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          ParaatHeroCard(
            accentColor: ParaatCategory.kennisbank.colorFor(scheme),
            icon: ParaatCategory.kennisbank.icon,
            title: 'Kennisbank',
            subtitle:
                'Naslagwerken, rampenzenders, PDF-handboeken & offline video’s',
          ),
          const SizedBox(height: 16),
          SegmentedButton<_KnowledgeFilter>(
            segments: const [
              ButtonSegment(value: _KnowledgeFilter.all, label: Text('Alles')),
              ButtonSegment(
                value: _KnowledgeFilter.articles,
                label: Text('Artikelen'),
              ),
              ButtonSegment(value: _KnowledgeFilter.pdfs, label: Text('PDF’s')),
              ButtonSegment(
                value: _KnowledgeFilter.videos,
                label: Text('Video’s'),
              ),
            ],
            selected: {_filter},
            onSelectionChanged: (sel) {
              setState(() => _filter = sel.first);
            },
          ),
          const SizedBox(height: 18),
          if (_filter == _KnowledgeFilter.all ||
              _filter == _KnowledgeFilter.pdfs) ...[
            Text(
              'PDF-handboeken (${docs.length})',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 10),
            for (final doc in docs) ...[
              Card(
                clipBehavior: Clip.antiAlias,
                child: ListTile(
                  leading: CircleAvatar(
                    radius: 22,
                    backgroundColor: scheme.error.withValues(alpha: 0.14),
                    foregroundColor: scheme.error,
                    child: const Icon(Icons.picture_as_pdf_rounded),
                  ),
                  title: Text(
                    doc.title,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    '${doc.summary}\n${doc.pages} pagina’s • ${doc.relativePath}',
                  ),
                  isThreeLine: true,
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => PdfViewerScreen(document: doc),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 10),
            ],
            const SizedBox(height: 8),
          ],
          if (_filter == _KnowledgeFilter.all ||
              _filter == _KnowledgeFilter.videos) ...[
            Text(
              'Offline instructievideo’s (${videos.length})',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 10),
            for (final video in videos) ...[
              Card(
                clipBehavior: Clip.antiAlias,
                child: ListTile(
                  leading: CircleAvatar(
                    radius: 22,
                    backgroundColor: scheme.primary.withValues(alpha: 0.16),
                    foregroundColor: scheme.primary,
                    child: const Icon(Icons.play_arrow_rounded, size: 28),
                  ),
                  title: Text(
                    video.title,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    '${video.summary}\nDuur ${video.durationLabel} • MP4 offline',
                  ),
                  isThreeLine: true,
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => VideoScreen(video: video),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 10),
            ],
            const SizedBox(height: 8),
          ],
          if (_filter == _KnowledgeFilter.all ||
              _filter == _KnowledgeFilter.articles) ...[
            Text(
              'Naslagartikelen (${kbArticles.length})',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 10),
            for (final article in kbArticles) ...[
              Card(
                clipBehavior: Clip.antiAlias,
                child: ListTile(
                  leading: CircleAvatar(
                    radius: 22,
                    backgroundColor: ParaatCategory.kennisbank
                        .colorFor(scheme)
                        .withValues(alpha: 0.16),
                    foregroundColor: ParaatCategory.kennisbank.colorFor(scheme),
                    child: const Icon(Icons.article_rounded),
                  ),
                  title: Text(
                    article.title,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(article.summary),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => GuideReaderScreen(guide: article),
                      ),
                    );
                  },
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
