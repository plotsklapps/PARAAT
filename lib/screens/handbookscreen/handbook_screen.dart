import 'package:material_ui/material_ui.dart';

import '../../models/ikredme_category.dart';
import '../../models/ikredme_handbook.dart';
import '../../state/ikredme_scope.dart';
import '../../utils/ui_helpers.dart';
import '../../widgets/ikredme_hero_card.dart';
import '../../widgets/ikredme_loading_view.dart';
import '../../widgets/ikredme_page_container.dart';
import '../guidesscreen/guide_reader_screen.dart';
import '../knowledgescreen/pdf_viewer_screen.dart';
import 'widgets/handbook_category_card.dart';
import 'widgets/handbook_topic_card.dart';

/// Herbruikbaar hoofdscherm voor elk IkRedMe-handboek (EHBO of Overleven)
/// met hoofdstuk-kaarten, directe zoekbalk en urgentiefilter.
class HandbookScreen extends StatefulWidget {
  const HandbookScreen({super.key, required this.kind});

  final HandbookKind kind;

  @override
  State<HandbookScreen> createState() => _HandbookScreenState();
}

class _HandbookScreenState extends State<HandbookScreen> {
  final _searchCtrl = TextEditingController();
  final _searchFocusNode = FocusNode(skipTraversal: true);
  HandbookUrgency? _urgencyFilter;

  @override
  void dispose() {
    _searchFocusNode.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final appState = IkRedMeScope.of(context);
    final handbookCtrl = appState.handbook;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final kind = widget.kind;

    if (handbookCtrl.isLoading) {
      return IkRedMeLoadingView(
        message: '${kind.shortLabel}-handboek laden...',
      );
    }

    final handbook = handbookCtrl.byKind(kind);
    if (handbook == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(kind.icon, size: 48, color: scheme.error),
              const SizedBox(height: 12),
              Text(
                handbookCtrl.errorFor(kind) ??
                    '${kind.shortLabel}-handboek kon niet worden geladen.',
                textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium,
              ),
            ],
          ),
        ),
      );
    }

    final query = _searchCtrl.text.trim();
    final isFiltering = query.isNotEmpty || _urgencyFilter != null;
    final filteredTopics = isFiltering
        ? handbook.search(query, urgencyFilter: _urgencyFilter)
        : const <HandbookTopic>[];

    final manifest = appState.library.manifest;
    final extraDocs = kind == HandbookKind.ehbo
        ? (manifest?.documents
                  .where((d) => d.category == IkRedMeCategory.ehbo)
                  .toList() ??
              const [])
        : const [];
    final checklistGuide = kind == HandbookKind.overleven
        ? manifest?.guideById('nood-checklist')
        : null;

    return IkRedMePageContainer(
      child: ListView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 36),
        children: [
          IkRedMeHeroCard(
            accentColor: kind.heroAccentColor(scheme),
            icon: kind.icon,
            title: kind.tabTitle,
            subtitle:
                '${handbook.categories.length} hoofdstukken • '
                '${handbook.totalTopicCount} onderwerpen (direct handelen & langdurige noodzorg)',
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _searchCtrl,
            focusNode: _searchFocusNode,
            textInputAction: TextInputAction.search,
            onTapOutside: dismissKeyboard,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: kind.searchHint,
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: query.isNotEmpty
                  ? IconButton(
                      tooltip: 'Wissen',
                      onPressed: () {
                        _searchCtrl.clear();
                        setState(() {});
                      },
                      icon: const Icon(Icons.close_rounded),
                    )
                  : null,
            ),
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                FilterChip(
                  selected: _urgencyFilter == null,
                  label: const Text('Alle hoofdstukken'),
                  onSelected: (_) => setState(() => _urgencyFilter = null),
                ),
                const SizedBox(width: 8),
                for (final u in HandbookUrgency.values) ...[
                  FilterChip(
                    selected: _urgencyFilter == u,
                    avatar: Icon(
                      u.icon,
                      size: 16,
                      color: _urgencyFilter == u ? null : u.colorFor(scheme),
                    ),
                    label: Text(u.label),
                    onSelected: (_) => setState(
                      () => _urgencyFilter = _urgencyFilter == u ? null : u,
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (isFiltering) ...[
            Text(
              'Resultaten (${filteredTopics.length})',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 10),
            if (filteredTopics.isEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      const Icon(Icons.search_off_rounded, size: 40),
                      const SizedBox(height: 8),
                      Text(
                        'Geen onderwerpen gevonden',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else
              for (final topic in filteredTopics) ...[
                HandbookTopicCard(topic: topic, showCategory: true),
                const SizedBox(height: 10),
              ],
          ] else ...[
            Text(
              'Hoofdstukken (${handbook.categories.length})',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 10),
            for (final category in handbook.categories) ...[
              HandbookCategoryCard(category: category),
              const SizedBox(height: 10),
            ],
            if (checklistGuide != null) ...[
              const SizedBox(height: 12),
              Text(
                'Interactieve checklist',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 10),
              Card(
                clipBehavior: Clip.antiAlias,
                child: ListTile(
                  leading: CircleAvatar(
                    radius: 22,
                    backgroundColor: scheme.primary.withValues(alpha: 0.16),
                    foregroundColor: scheme.primary,
                    child: const Icon(Icons.checklist_rounded),
                  ),
                  title: Text(
                    checklistGuide.title,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(checklistGuide.summary),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => pushIkRedMePage<void>(
                    context,
                    GuideReaderScreen(guide: checklistGuide),
                  ),
                ),
              ),
            ],
            if (extraDocs.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                'PDF-handboeken',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 10),
              for (final doc in extraDocs) ...[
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
                    onTap: () => pushIkRedMePage<void>(
                      context,
                      PdfViewerScreen(document: doc),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
              ],
            ],
            if (handbook.disclaimer.isNotEmpty) ...[
              const SizedBox(height: 12),
              Card.outlined(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.info_outline_rounded, size: 18),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          handbook.disclaimer,
                          style: theme.textTheme.bodySmall?.copyWith(
                            height: 1.4,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}
