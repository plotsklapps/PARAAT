import 'package:material_ui/material_ui.dart';

import '../../constants/app_constants.dart';
import '../../state/ikredme_scope.dart';
import '../../widgets/ikredme_page_container.dart';
import '../../widgets/ikredme_section_header.dart';
import 'widgets/disclaimer_card.dart';
import 'widgets/live_command_card.dart';
import 'widgets/official_links_grid.dart';
import 'widgets/preparedness_section.dart';
import 'widgets/quick_search_bar.dart';
import 'widgets/urgent_guides_grid.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final appState = IkRedMeScope.of(context);
    final manifest = appState.library.manifest;

    if (manifest == null) {
      return const Center(
        child: Text('Geen ${IkRedMeConstants.appName}-inhoud geladen.'),
      );
    }

    final urgentGuides = manifest.guides.where((g) => g.urgent).toList();
    final urgentHandbookTopics = appState.handbook.featuredUrgentTopics;
    final checklistGuide = manifest.guideById('nood-checklist');
    final totalOfflineTopics =
        manifest.guides.length + appState.handbook.allTopics.length;

    return IkRedMePageContainer(
      maxWidth: 1024,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 36),
        children: [
          LiveCommandCard(appState: appState, guideCount: totalOfflineTopics),
          const SizedBox(height: 14),
          const QuickSearchBar(),
          const SizedBox(height: 18),
          PreparednessSection(
            appState: appState,
            checklistGuide: checklistGuide,
          ),
          const SizedBox(height: 24),
          IkRedMeSectionHeader(
            icon: Icons.emergency_rounded,
            iconColor: Theme.of(context).colorScheme.error,
            title: 'Direct handelen (Spoed)',
          ),
          const SizedBox(height: 12),
          UrgentGuidesGrid(
            handbookTopics: urgentHandbookTopics,
            guides: urgentGuides,
          ),
          const SizedBox(height: 26),
          const IkRedMeSectionHeader(
            icon: Icons.public_rounded,
            title: 'Officiële overheidswebsites (NL)',
          ),
          const SizedBox(height: 10),
          const OfficialLinksGrid(),
          const SizedBox(height: 20),
          const DisclaimerCard(),
        ],
      ),
    );
  }
}
