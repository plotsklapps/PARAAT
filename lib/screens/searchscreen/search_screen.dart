import 'package:material_ui/material_ui.dart';

import '../../models/paraat_guide.dart';
import '../../state/paraat_scope.dart';
import '../../utils/ui_helpers.dart';
import '../../widgets/paraat_home_action_button.dart';
import '../../widgets/paraat_page_container.dart';
import '../guidesscreen/guide_reader_screen.dart';
import '../handbookscreen/handbook_topic_screen.dart';
import '../knowledgescreen/pdf_viewer_screen.dart';
import '../knowledgescreen/video_screen.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key, this.initialQuery = ''});

  final String initialQuery;

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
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
    final appState = ParaatScope.read(context);
    switch (hit.kind) {
      case SearchHitKind.handbookTopic:
        if (hit.handbookTopic != null) {
          pushParaatPage<void>(
            context,
            HandbookTopicScreen(topic: hit.handbookTopic!),
          );
        }
      case SearchHitKind.guide:
        if (hit.guide != null) {
          pushParaatPage<void>(context, GuideReaderScreen(guide: hit.guide!));
        }
      case SearchHitKind.document:
        if (hit.document != null) {
          pushParaatPage<void>(
            context,
            PdfViewerScreen(document: hit.document!),
          );
        }
      case SearchHitKind.video:
        if (hit.video != null) {
          pushParaatPage<void>(context, VideoScreen(video: hit.video!));
        }
      case SearchHitKind.place:
        if (hit.place != null) {
          appState.navigation.openPlaceOnMap(hit.place!);
          Navigator.of(context).pop();
        }
    }
  }

  IconData _iconForHit(ParaatSearchHit hit) {
    return switch (hit.kind) {
      SearchHitKind.handbookTopic =>
        hit.handbookTopic?.urgency.icon ?? hit.category.icon,
      SearchHitKind.guide => hit.category.icon,
      SearchHitKind.document => Icons.picture_as_pdf_rounded,
      SearchHitKind.video => Icons.play_circle_fill_rounded,
      SearchHitKind.place => hit.place?.kindIcon ?? Icons.place_rounded,
    };
  }

  @override
  Widget build(BuildContext context) {
    final appState = ParaatScope.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final query = _controller.text.trim();
    final hits = appState.searchAll(query);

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
          const ParaatHomeActionButton(),
          const SizedBox(width: 4),
        ],
      ),
      body: ParaatPageContainer(
        maxWidth: 860,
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
                      const Icon(Icons.search_off_rounded, size: 48),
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
                        color: hit.category.colorFor(scheme),
                      ),
                      title: Text(
                        hit.title,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(hit.subtitle),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => _openHit(hit),
                    ),
                  );
                },
              ),
      ),
    );
  }
}
