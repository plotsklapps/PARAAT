import 'package:material_ui/material_ui.dart';

import '../../models/ehbo_handbook.dart';
import '../../models/paraat_category.dart';
import '../../state/paraat_scope.dart';
import '../../utils/ui_helpers.dart';
import '../../widgets/paraat_hero_card.dart';
import '../../widgets/paraat_loading_view.dart';
import '../../widgets/paraat_page_container.dart';
import '../knowledgescreen/pdf_viewer_screen.dart';
import 'widgets/ehbo_category_card.dart';
import 'widgets/ehbo_topic_card.dart';

/// Hoofdscherm voor het EHBO-tabblad met de 8 hoofdstukken van het
/// PARAAT. Noodhandboek, directe zoekfunctie en urgentiefilter.
class EhboScreen extends StatefulWidget {
  const EhboScreen({super.key});

  @override
  State<EhboScreen> createState() => _EhboScreenState();
}

class _EhboScreenState extends State<EhboScreen> {
  final _searchCtrl = TextEditingController();
  EhboUrgency? _urgencyFilter;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final appState = ParaatScope.of(context);
    final handbookCtrl = appState.handbook;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    if (handbookCtrl.isLoading) {
      return const ParaatLoadingView(message: 'EHBO-handboek laden...');
    }

    final handbook = handbookCtrl.handbook;
    if (handbook == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.medical_services_outlined,
                size: 48,
                color: scheme.error,
              ),
              const SizedBox(height: 12),
              Text(
                handbookCtrl.errorMessage ??
                    'EHBO-noodhandboek kon niet worden geladen.',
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
        : const <EhboTopic>[];

    final ehboDocs =
        appState.library.manifest?.documents
            .where((d) => d.category == ParaatCategory.ehbo)
            .toList() ??
        const [];

    return ParaatPageContainer(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 36),
        children: [
          ParaatHeroCard(
            accentColor: scheme.error,
            icon: ParaatCategory.ehbo.icon,
            title: 'Eerste Hulp (EHBO)',
            subtitle:
                '${handbook.categories.length} hoofdstukken • '
                '${handbook.totalTopicCount} onderwerpen (acute hulp & als hulp uitblijft)',
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _searchCtrl,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: 'Zoek op klacht of letsel (bijv. reanimatie, bloeding, beet)...',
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
                for (final u in EhboUrgency.values) ...[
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
                        'Geen EHBO-onderwerpen gevonden',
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
                EhboTopicCard(topic: topic, showCategory: true),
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
              EhboCategoryCard(category: category),
              const SizedBox(height: 10),
            ],
            if (ehboDocs.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                'PDF-handboeken',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 10),
              for (final doc in ehboDocs) ...[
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
