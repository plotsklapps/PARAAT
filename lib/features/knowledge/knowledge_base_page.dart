import 'package:material_ui/material_ui.dart';

import '../../app/app_state.dart';
import '../../core/models/paraat_models.dart';
import '../guides/guide_reader_page.dart';
import 'offline_video_page.dart';
import 'pdf_viewer_page.dart';

enum _KnowledgeFilter { all, articles, pdfs, videos }

class KnowledgeBasePage extends StatefulWidget {
  const KnowledgeBasePage({super.key});

  @override
  State<KnowledgeBasePage> createState() => _KnowledgeBasePageState();
}

class _KnowledgeBasePageState extends State<KnowledgeBasePage> {
  _KnowledgeFilter _filter = _KnowledgeFilter.all;

  @override
  Widget build(BuildContext context) {
    final appState = ParaatScope.of(context);
    final manifest = appState.manifest;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    if (manifest == null) {
      return const Center(child: Text('Geen kennisbank geladen.'));
    }

    final kbArticles = manifest.guidesForCategory(ParaatCategory.kennisbank);
    final docs = manifest.documents;
    final videos = manifest.videos;

    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 960),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          children: [
            Card(
              color: ParaatCategory.kennisbank.accentColor.withValues(
                alpha: 0.14,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
                side: BorderSide(
                  color: ParaatCategory.kennisbank.accentColor.withValues(
                    alpha: 0.45,
                  ),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: ParaatCategory.kennisbank.accentColor.withValues(
                          alpha: 0.2,
                        ),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(
                        ParaatCategory.kennisbank.icon,
                        size: 30,
                        color: ParaatCategory.kennisbank.accentColor,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Kennisbank',
                            style: theme.textTheme.headlineSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Naslagwerken, rampenzenders, PDF-handboeken & offline video’s',
                            style: theme.textTheme.bodyMedium?.copyWith(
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
            const SizedBox(height: 16),
            SegmentedButton<_KnowledgeFilter>(
              segments: const [
                ButtonSegment(
                  value: _KnowledgeFilter.all,
                  label: Text('Alles'),
                ),
                ButtonSegment(
                  value: _KnowledgeFilter.articles,
                  label: Text('Artikelen'),
                ),
                ButtonSegment(
                  value: _KnowledgeFilter.pdfs,
                  label: Text('PDF’s'),
                ),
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
                  child: ListTile(
                    leading: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: scheme.error.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        Icons.picture_as_pdf_rounded,
                        color: scheme.error,
                      ),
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
                          builder: (_) => PdfViewerPage(document: doc),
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
                  child: ListTile(
                    leading: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: scheme.primary.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        Icons.play_arrow_rounded,
                        color: scheme.primary,
                        size: 28,
                      ),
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
                          builder: (_) => OfflineVideoPage(video: video),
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
                  child: ListTile(
                    leading: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: ParaatCategory.kennisbank.accentColor.withValues(
                          alpha: 0.16,
                        ),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        Icons.article_rounded,
                        color: ParaatCategory.kennisbank.accentColor,
                      ),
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
                          builder: (_) => GuideReaderPage(guide: article),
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
      ),
    );
  }
}
