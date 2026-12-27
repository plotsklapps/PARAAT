import 'package:material_ui/material_ui.dart';

import '../../app/app_state.dart';
import '../../core/models/paraat_models.dart';
import '../guides/guide_reader_page.dart';
import '../knowledge/offline_video_page.dart';
import '../knowledge/pdf_viewer_page.dart';

class GlobalSearchPage extends StatefulWidget {
  const GlobalSearchPage({super.key, this.initialQuery = ''});

  final String initialQuery;

  @override
  State<GlobalSearchPage> createState() => _GlobalSearchPageState();
}

class _GlobalSearchPageState extends State<GlobalSearchPage> {
  late final TextEditingController _controller;

  static const _quickQueries = <String>[
    'Reanimatie',
    'Bloeding',
    'Drinkwater',
    'Stroomuitval',
    'Rampenzender',
    'Ziekenhuis',
    'Checklist',
  ];

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialQuery);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _openHit(ParaatSearchHit hit) {
    final appState = ParaatScope.of(context);
    switch (hit.kind) {
      case SearchHitKind.guide:
        if (hit.guide != null) {
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => GuideReaderPage(guide: hit.guide!),
            ),
          );
        }
      case SearchHitKind.document:
        if (hit.document != null) {
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => PdfViewerPage(document: hit.document!),
            ),
          );
        }
      case SearchHitKind.video:
        if (hit.video != null) {
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => OfflineVideoPage(video: hit.video!),
            ),
          );
        }
      case SearchHitKind.place:
        if (hit.place != null) {
          appState.openPlaceOnMap(hit.place!);
          Navigator.of(context).pop();
        }
    }
  }

  IconData _iconForHit(ParaatSearchHit hit) {
    switch (hit.kind) {
      case SearchHitKind.guide:
        return hit.category.icon;
      case SearchHitKind.document:
        return Icons.picture_as_pdf_rounded;
      case SearchHitKind.video:
        return Icons.play_circle_fill_rounded;
      case SearchHitKind.place:
        return hit.place?.kind == 'ziekenhuis'
            ? Icons.local_hospital_rounded
            : Icons.place_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final appState = ParaatScope.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final query = _controller.text.trim();
    final hits = appState.search(query);

    return Scaffold(
      appBar: AppBar(
        title: TextField(
          controller: _controller,
          autofocus: true,
          onChanged: (_) => setState(() {}),
          decoration: const InputDecoration(
            hintText: 'Zoek offline in gidsen, PDF’s, video’s en plaatsen...',
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            filled: false,
          ),
        ),
        actions: [
          if (query.isNotEmpty)
            IconButton(
              onPressed: () {
                _controller.clear();
                setState(() {});
              },
              icon: const Icon(Icons.close_rounded),
            ),
        ],
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 860),
          child: query.isEmpty
              ? ListView(
                  padding: const EdgeInsets.all(20),
                  children: [
                    Text(
                      'Snelle noodzoektermen',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final q in _quickQueries)
                          ActionChip(
                            avatar: const Icon(Icons.search_rounded, size: 16),
                            label: Text(q),
                            onPressed: () {
                              _controller.text = q;
                              setState(() {});
                            },
                          ),
                      ],
                    ),
                  ],
                )
              : hits.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.search_off_rounded,
                                size: 48, color: scheme.onSurfaceVariant),
                            const SizedBox(height: 10),
                            Text(
                              'Geen resultaten voor "$query"',
                              style: theme.textTheme.titleMedium,
                            ),
                          ],
                        ),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.all(16),
                      itemCount: hits.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final hit = hits[index];
                        return Card(
                          child: ListTile(
                            leading: Icon(
                              _iconForHit(hit),
                              color: hit.category.accentColor,
                            ),
                            title: Text(
                              hit.title,
                              style:
                                  const TextStyle(fontWeight: FontWeight.w700),
                            ),
                            subtitle: Text(hit.subtitle),
                            trailing: const Icon(Icons.chevron_right_rounded),
                            onTap: () => _openHit(hit),
                          ),
                        );
                      },
                    ),
        ),
      ),
    );
  }
}
