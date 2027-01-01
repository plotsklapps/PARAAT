import 'package:material_ui/material_ui.dart';

import '../../../constants/app_constants.dart';
import '../../../models/ikredme_guide.dart';
import '../../../state/ikredme_app_state.dart';
import '../../../utils/ui_helpers.dart';
import '../../guidesscreen/guide_reader_screen.dart';
import 'quick_action_card.dart';

class PreparednessSection extends StatelessWidget {
  const PreparednessSection({
    super.key,
    required this.appState,
    required this.checklistGuide,
  });

  final IkRedMeAppState appState;
  final IkRedMeGuide? checklistGuide;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final province = appState.selectedProvinceInfo;
    final plan = appState.noodplan.plan;

    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 620;
        final planCard = QuickActionCard(
          accentColor: scheme.primary,
          icon: Icons.assignment_turned_in_rounded,
          title: 'Mijn Noodplan • ${province.name}',
          subtitle:
              '${province.broadcaster} (${province.frequencies.split(' • ').first})',
          footnote: '${plan.filledStepsCount} van 5 onderdelen ingevuld',
          onTap: () => appState.navigation.selectTab(IkRedMeTab.noodplan.index),
        );

        final checklistCard = QuickActionCard(
          accentColor: scheme.tertiary,
          icon: Icons.checklist_rounded,
          title: '72-uurs Noodpakket (Denk vooruit)',
          subtitle:
              'Advies: ${plan.recommendedWaterLiters}L water • €${plan.recommendedCashEuros} contant',
          footnote: 'Tik om af te vinken',
          onTap: checklistGuide == null
              ? null
              : () => pushIkRedMePage<void>(
                  context,
                  GuideReaderScreen(guide: checklistGuide!),
                ),
        );

        if (wide) {
          return Row(
            children: [
              Expanded(child: planCard),
              const SizedBox(width: 12),
              Expanded(child: checklistCard),
            ],
          );
        }
        return Column(
          children: [planCard, const SizedBox(height: 10), checklistCard],
        );
      },
    );
  }
}
