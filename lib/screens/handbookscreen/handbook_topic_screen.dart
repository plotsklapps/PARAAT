import 'package:material_ui/material_ui.dart';

import '../../models/ikredme_handbook.dart';
import '../../utils/ui_helpers.dart';
import '../../widgets/ikredme_home_action_button.dart';
import '../../widgets/ikredme_page_container.dart';
import 'widgets/handbook_illustration_card.dart';
import 'widgets/handbook_scenario_card.dart';
import 'widgets/handbook_section_card.dart';
import 'widgets/handbook_urgency_chip.dart';

/// Detail- en leesscherm voor één onderwerp uit het EHBO- of Overleven-handboek.
class HandbookTopicScreen extends StatefulWidget {
  const HandbookTopicScreen({super.key, required this.topic});

  final HandbookTopic topic;

  @override
  State<HandbookTopicScreen> createState() => _HandbookTopicScreenState();
}

class _HandbookTopicScreenState extends State<HandbookTopicScreen> {
  double _textScale = 1.0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final topic = widget.topic;

    return Scaffold(
      appBar: AppBar(
        title: Text(topic.title),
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
          const IkRedMeHomeActionButton(),
          const SizedBox(width: 4),
        ],
      ),
      body: MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(_textScale)),
        child: IkRedMePageContainer(
          maxWidth: 820,
          child: SelectionArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    HandbookUrgencyChip(urgency: topic.urgency),
                    Chip(
                      visualDensity: VisualDensity.compact,
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      avatar: Icon(topic.kind.icon, size: 16),
                      label: Text(topic.categoryName),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                if (topic.exampleScenario.isNotEmpty) ...[
                  HandbookScenarioCard(scenario: topic.exampleScenario),
                  const SizedBox(height: 14),
                ],
                HandbookIllustrationCard(
                  illustrationId: topic.illustrationId,
                  title: topic.title,
                ),
                HandbookSectionCard(
                  title: 'Doe dit',
                  subtitle: topic.kind.doThisSubtitle,
                  icon: Icons.check_circle_rounded,
                  accentColor: ikRedMeSuccessColor(scheme),
                  items: topic.doThis,
                  numbered: true,
                  tintBackground: true,
                ),
                if (topic.whenHelpIsUnavailable.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  HandbookSectionCard(
                    title: 'Als hulp uitblijft',
                    subtitle: topic.kind.whenHelpUnavailableSubtitle,
                    icon: Icons.health_and_safety_rounded,
                    accentColor: scheme.secondary,
                    items: topic.whenHelpIsUnavailable,
                    tintBackground: true,
                  ),
                ],
                if (topic.doNot.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  HandbookSectionCard(
                    title: 'Doe dit NIET',
                    subtitle: 'Voorkom extra schade of gevaar',
                    icon: Icons.block_rounded,
                    accentColor: scheme.error,
                    items: topic.doNot,
                    tintBackground: true,
                  ),
                ],
                if (topic.watchOut.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  HandbookSectionCard(
                    title: 'Let op',
                    icon: Icons.warning_amber_rounded,
                    accentColor: scheme.secondary,
                    items: topic.watchOut,
                  ),
                ],
                if (topic.tips.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  HandbookSectionCard(
                    title: 'Praktische tips',
                    icon: Icons.lightbulb_outline_rounded,
                    accentColor: scheme.primary,
                    items: topic.tips,
                  ),
                ],
                if (topic.sources.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Card(
                    margin: EdgeInsets.zero,
                    child: ListTile(
                      leading: Icon(
                        Icons.verified_outlined,
                        color: scheme.primary,
                      ),
                      title: Text(
                        'Bronnen',
                        style: theme.textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      subtitle: Text(topic.sources.join(' • ')),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
