import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../models/paraat_guide.dart';
import '../../state/paraat_scope.dart';
import '../../widgets/paraat_home_action_button.dart';
import '../../widgets/paraat_loading_view.dart';

class GuideReaderScreen extends StatefulWidget {
  const GuideReaderScreen({super.key, required this.guide});

  final ParaatGuide guide;

  @override
  State<GuideReaderScreen> createState() => _GuideReaderScreenState();
}

class _GuideReaderScreenState extends State<GuideReaderScreen> {
  double _textScale = 1.0;
  Future<String>? _markdownFuture;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _markdownFuture ??= ParaatScope.of(context).library
        .loadGuideMarkdown(widget.guide);
  }

  List<_ChecklistSection> _extractChecklistSections(String markdown) {
    final sections = <_ChecklistSection>[];
    var currentHeading = 'Checklist';
    var currentItems = <String>[];

    for (final rawLine in markdown.split('\n')) {
      final line = rawLine.trim();
      if (line.startsWith('## ')) {
        if (currentItems.isNotEmpty) {
          sections.add(_ChecklistSection(currentHeading, currentItems));
          currentItems = <String>[];
        }
        currentHeading = line.substring(3).trim();
      } else if (line.startsWith('- [ ] ') || line.startsWith('- [x] ')) {
        currentItems.add(line.substring(6).trim());
      }
    }
    if (currentItems.isNotEmpty) {
      sections.add(_ChecklistSection(currentHeading, currentItems));
    }
    return sections;
  }

  String _stripChecklistLines(String markdown) {
    final lines = markdown.split('\n');
    final kept = <String>[];
    for (final line in lines) {
      final trimmed = line.trim();
      if (trimmed.startsWith('- [ ] ') || trimmed.startsWith('- [x] ')) {
        continue;
      }
      if (trimmed.startsWith('## ')) {
        // Sla kopjes over die uitsluitend bij de checklist horen.
        continue;
      }
      kept.add(line);
    }
    return kept.join('\n').trim();
  }

  @override
  Widget build(BuildContext context) {
    final appState = ParaatScope.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final cat = widget.guide.category;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.guide.title),
        actions: [
          IconButton(
            tooltip: 'Tekst kleiner',
            onPressed: _textScale > 0.85
                ? () => setState(() => _textScale -= 0.1)
                : null,
            icon: const Icon(Icons.text_decrease_rounded),
          ),
          IconButton(
            tooltip: 'Tekst groter',
            onPressed: _textScale < 1.5
                ? () => setState(() => _textScale += 0.1)
                : null,
            icon: const Icon(Icons.text_increase_rounded),
          ),
          const ParaatHomeActionButton(),
          const SizedBox(width: 4),
        ],
      ),
      body: FutureBuilder<String>(
        future: _markdownFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const ParaatLoadingView(message: 'Noodgids laden...');
          }
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.error_outline_rounded,
                      size: 48,
                      color: scheme.error,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Kon gids niet laden vanaf de PARAAT.-stick.',
                      style: theme.textTheme.titleMedium,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${snapshot.error}',
                      style: theme.textTheme.bodySmall,
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            );
          }

          final markdown = snapshot.data ?? '';
          final checklistSections = _extractChecklistSections(markdown);
          final hasChecklist = checklistSections.isNotEmpty;
          final introMarkdown = hasChecklist
              ? _stripChecklistLines(markdown)
              : markdown;

          final totalItems = checklistSections.fold<int>(
            0,
            (sum, s) => sum + s.items.length,
          );
          var doneItems = 0;
          if (hasChecklist) {
            for (final sec in checklistSections) {
              for (final item in sec.items) {
                if (appState.noodplan.isChecklistDone(
                  '${widget.guide.id}:$item',
                )) {
                  doneItems++;
                }
              }
            }
          }

          return Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 820),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 40),
                children: [
                  // Categorie- en spoedbadge
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      Chip(
                        avatar: Icon(
                          cat.icon,
                          size: 18,
                          color: cat.colorFor(scheme),
                        ),
                        label: Text(cat.label),
                      ),
                      if (widget.guide.urgent)
                        Chip(
                          backgroundColor: scheme.errorContainer,
                          avatar: Icon(
                            Icons.priority_high_rounded,
                            size: 18,
                            color: scheme.onErrorContainer,
                          ),
                          label: Text(
                            'SPOED',
                            style: TextStyle(
                              color: scheme.onErrorContainer,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      Chip(
                        avatar: const Icon(Icons.schedule_rounded, size: 16),
                        label: Text('${widget.guide.readMinutes} min leestijd'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  if (introMarkdown.isNotEmpty)
                    MediaQuery(
                      data: MediaQuery.of(context)
                          .copyWith(textScaler: TextScaler.linear(_textScale)),
                      child: SelectionArea(
                        child: MarkdownBody(
                          data: introMarkdown,
                          styleSheet: MarkdownStyleSheet(
                            h1: theme.textTheme.headlineMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                              height: 1.25,
                            ),
                            h2: theme.textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: scheme.primary,
                              height: 1.4,
                            ),
                            h3: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                              height: 1.35,
                            ),
                            p: theme.textTheme.bodyLarge?.copyWith(
                              height: 1.55,
                            ),
                            strong: theme.textTheme.bodyLarge?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                            em: theme.textTheme.bodyLarge?.copyWith(
                              fontStyle: FontStyle.italic,
                            ),
                            code: theme.textTheme.bodyMedium?.copyWith(
                              fontFamily: 'monospace',
                              backgroundColor: scheme.surfaceContainerHigh,
                            ),
                            listBullet: theme.textTheme.bodyLarge?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: scheme.primary,
                            ),
                            blockquote: theme.textTheme.bodyLarge?.copyWith(
                              height: 1.45,
                            ),
                            blockquoteDecoration: BoxDecoration(
                              color: scheme.errorContainer.withValues(
                                alpha: 0.35,
                              ),
                              borderRadius: BorderRadius.circular(12),
                              border: Border(
                                left: BorderSide(color: scheme.error, width: 4),
                              ),
                            ),
                            blockquotePadding: const EdgeInsets.all(14),
                            horizontalRuleDecoration: BoxDecoration(
                              border: Border(
                                top: BorderSide(color: scheme.outlineVariant),
                              ),
                            ),
                            tableHead: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                            tableBody: theme.textTheme.bodyMedium,
                            tableBorder: TableBorder.all(
                              color: scheme.outlineVariant,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            tableCellsPadding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 8,
                            ),
                          ),
                        ),
                      ),
                    ),

                  if (hasChecklist) ...[
                    const SizedBox(height: 20),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  Icons.checklist_rounded,
                                  color: scheme.primary,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    'Voortgang: $doneItems van $totalItems gereed',
                                    style: theme.textTheme.titleMedium
                                        ?.copyWith(fontWeight: FontWeight.w700),
                                  ),
                                ),
                                Text(
                                  '${totalItems == 0 ? 0 : ((doneItems / totalItems) * 100).round()}%',
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    color: scheme.primary,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: LinearProgressIndicator(
                                minHeight: 10,
                                value: totalItems == 0
                                    ? 0
                                    : doneItems / totalItems,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    for (final section in checklistSections) ...[
                      Padding(
                        padding: const EdgeInsets.only(top: 12, bottom: 8),
                        child: Text(
                          section.title,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: scheme.primary,
                          ),
                        ),
                      ),
                      Card(
                        child: Column(
                          children: [
                            for (var i = 0; i < section.items.length; i++) ...[
                              Builder(
                                builder: (context) {
                                  final itemText = section.items[i];
                                  final key = '${widget.guide.id}:$itemText';
                                  final checked = appState.noodplan
                                      .isChecklistDone(key);
                                  return CheckboxListTile(
                                    value: checked,
                                    controlAffinity:
                                        ListTileControlAffinity.leading,
                                    title: Text(
                                      itemText,
                                      style: TextStyle(
                                        decoration: checked
                                            ? TextDecoration.lineThrough
                                            : null,
                                      ),
                                    ),
                                    onChanged: (_) => appState.noodplan
                                        .toggleChecklistItem(key),
                                  );
                                },
                              ),
                              if (i < section.items.length - 1)
                                const Divider(height: 1),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ],

                  const SizedBox(height: 24),
                  Card(
                    clipBehavior: Clip.antiAlias,
                    child: ListTile(
                      onTap: widget.guide.sourceUrl == null
                          ? null
                          : () async {
                              final uri = Uri.tryParse(widget.guide.sourceUrl!);
                              if (uri != null) {
                                await launchUrl(
                                  uri,
                                  mode: LaunchMode.externalApplication,
                                );
                              }
                            },
                      leading: Icon(
                        Icons.verified_outlined,
                        color: scheme.primary,
                      ),
                      title: Text(
                        'Bron: ${widget.guide.sourceName ?? 'Rijksoverheid / Denk vooruit (CC0 1.0)'}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      subtitle: widget.guide.sourceUrl != null
                          ? Text(
                              widget.guide.sourceUrl!,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: scheme.primary,
                              ),
                            )
                          : null,
                      trailing: widget.guide.sourceUrl != null
                          ? const Icon(Icons.open_in_new_rounded, size: 16)
                          : null,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _ChecklistSection {
  const _ChecklistSection(this.title, this.items);

  final String title;
  final List<String> items;
}
