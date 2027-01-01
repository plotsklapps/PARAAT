import 'package:material_ui/material_ui.dart';

import '../../data/nl_provinces.dart';
import '../../models/ikredme_guide.dart';
import '../../state/ikredme_app_state.dart';
import '../../state/ikredme_scope.dart';
import '../../utils/formatters.dart';
import '../../utils/ui_helpers.dart';
import '../../widgets/ikredme_hero_card.dart';
import '../guidesscreen/guide_reader_screen.dart';
import 'widgets/counter_tile.dart';

class NoodplanScreen extends StatefulWidget {
  const NoodplanScreen({super.key});

  @override
  State<NoodplanScreen> createState() => _NoodplanScreenState();
}

class _NoodplanScreenState extends State<NoodplanScreen> {
  final _localMeetCtrl = TextEditingController();
  final _regionalMeetCtrl = TextEditingController();
  final _contactNameCtrl = TextEditingController();
  final _contactPhoneCtrl = TextEditingController();
  final _shutoffCtrl = TextEditingController();
  final _medicalCtrl = TextEditingController();
  final _neighborCtrl = TextEditingController();

  bool _hydrated = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_hydrated) {
      final plan = IkRedMeScope.of(context).noodplan.plan;
      _localMeetCtrl.text = plan.localMeetingPoint;
      _regionalMeetCtrl.text = plan.regionalMeetingPoint;
      _contactNameCtrl.text = plan.emergencyContactName;
      _contactPhoneCtrl.text = plan.emergencyContactPhone;
      _shutoffCtrl.text = plan.utilityShutoffNotes;
      _medicalCtrl.text = plan.medicalNotes;
      _neighborCtrl.text = plan.neighborHelpNotes;
      _hydrated = true;
    }
  }

  @override
  void dispose() {
    _localMeetCtrl.dispose();
    _regionalMeetCtrl.dispose();
    _contactNameCtrl.dispose();
    _contactPhoneCtrl.dispose();
    _shutoffCtrl.dispose();
    _medicalCtrl.dispose();
    _neighborCtrl.dispose();
    super.dispose();
  }

  Future<void> _saveFields(
    IkRedMeAppState appState, {
    bool showToast = false,
  }) async {
    final updated = appState.noodplan.plan.copyWith(
      localMeetingPoint: _localMeetCtrl.text.trim(),
      regionalMeetingPoint: _regionalMeetCtrl.text.trim(),
      emergencyContactName: _contactNameCtrl.text.trim(),
      emergencyContactPhone: _contactPhoneCtrl.text.trim(),
      utilityShutoffNotes: _shutoffCtrl.text.trim(),
      medicalNotes: _medicalCtrl.text.trim(),
      neighborHelpNotes: _neighborCtrl.text.trim(),
    );
    await appState.noodplan.save(updated);
    if (showToast && mounted) {
      showIkRedMeSnackBar(
        context,
        'Mijn Noodplan lokaal opgeslagen (ook offline beschikbaar).',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final appState = IkRedMeScope.of(context);
    final noodplanCtrl = appState.noodplan;
    final plan = noodplanCtrl.plan;
    final provinceInfo = appState.selectedProvinceInfo;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    final checklistGuide = appState.library.manifest?.guides
        .cast<IkRedMeGuide?>()
        .firstWhere((g) => g?.id == 'nood-checklist', orElse: () => null);

    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 920),
        child: ListView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
          children: [
            // Header
            const IkRedMeHeroCard(
              icon: Icons.assignment_turned_in_rounded,
              title: 'Mijn Noodplan (Denk vooruit)',
              subtitle:
                  'Leg vooraf jouw provincie, noodpakket, verzamelpunten en afspraken vast. '
                  'Alles wordt veilig lokaal op dit toestel opgeslagen en is altijd offline raadpleegbaar.',
            ),

            const SizedBox(height: 16),

            // Provincie & Rampenzender
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Jouw provincie & regionale rampenzender',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 10),
                    DropdownMenu<String>(
                      initialSelection: provinceInfo.name,
                      expandedInsets: EdgeInsets.zero,
                      requestFocusOnTap: false,
                      enableSearch: false,
                      label: const Text('Provincie in Nederland'),
                      leadingIcon: const Icon(Icons.location_on_rounded),
                      dropdownMenuEntries: [
                        for (final p in IkRedMeNetherlandsData.provinces)
                          DropdownMenuEntry(value: p.name, label: p.name),
                      ],
                      onSelected: (value) {
                        if (value != null) {
                          noodplanCtrl.save(plan.copyWith(province: value));
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    Card.outlined(
                      margin: EdgeInsets.zero,
                      child: ListTile(
                        leading: Icon(
                          Icons.radio_rounded,
                          size: 28,
                          color: scheme.primary,
                        ),
                        title: Text(
                          provinceInfo.broadcaster,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        subtitle: Text(
                          '${provinceInfo.frequencies}\nLandelijke nieuwszender: NPO Radio 1',
                        ),
                        isThreeLine: true,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 16),

            // Stap 1: Noodpakket & 72-uurs richtlijn calculator
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Stap 1 • Noodpakket voor jouw huishouden (72 uur)',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: CounterTile(
                            label: 'Volwassenen',
                            value: plan.adultsCount,
                            min: 1,
                            onChanged: (v) => noodplanCtrl.save(
                              plan.copyWith(adultsCount: v),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: CounterTile(
                            label: 'Kinderen',
                            value: plan.childrenCount,
                            min: 0,
                            onChanged: (v) => noodplanCtrl.save(
                              plan.copyWith(childrenCount: v),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        Chip(
                          avatar: const Icon(
                            Icons.water_drop_rounded,
                            size: 18,
                          ),
                          label: Text(
                            'Drinkwater-advies: ${plan.recommendedWaterLiters} liter',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                        Chip(
                          avatar: const Icon(Icons.euro_rounded, size: 18),
                          label: Text(
                            'Contant geld advies: €${plan.recommendedCashEuros}',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Card.filled(
                      margin: EdgeInsets.zero,
                      color: plan.isKitCheckOverdue
                          ? scheme.errorContainer.withValues(alpha: 0.35)
                          : ikRedMeSuccessColor(scheme).withValues(alpha: 0.16),
                      child: ListTile(
                        dense: true,
                        leading: Icon(
                          plan.isKitCheckOverdue
                              ? Icons.schedule_rounded
                              : Icons.verified_rounded,
                          color: plan.isKitCheckOverdue
                              ? scheme.error
                              : ikRedMeSuccessColor(scheme),
                        ),
                        title: Text(
                          'Laatste controle (elke 6 mnd aanbevolen): '
                          '${formatDutchDate(plan.lastKitCheckDate)}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        trailing: TextButton(
                          onPressed: noodplanCtrl.markKitCheckedToday,
                          child: const Text('Gecontroleerd'),
                        ),
                      ),
                    ),
                    if (checklistGuide != null) ...[
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: () => pushIkRedMePage<void>(
                            context,
                            GuideReaderScreen(guide: checklistGuide),
                          ),
                          icon: const Icon(Icons.checklist_rounded),
                          label: const Text(
                            'Open officiële 72-uurs noodpakket checklist',
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),

            const SizedBox(height: 16),

            // Stap 2 & 3: Afspraken, contacten, afsluitkranen, buren
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Stap 2 & 3 • Afspraken, contacten & elkaar helpen',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: _localMeetCtrl,
                      onTapOutside: dismissKeyboard,
                      decoration: const InputDecoration(
                        labelText:
                            'Lokaal verzamelpunt (bijv. plein of school)',
                        prefixIcon: Icon(Icons.place_rounded),
                      ),
                      onChanged: (_) => _saveFields(appState),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _regionalMeetCtrl,
                      onTapOutside: dismissKeyboard,
                      decoration: const InputDecoration(
                        labelText:
                            'Verzamelpunt buiten de regio (bij evacuatie)',
                        prefixIcon: Icon(Icons.alt_route_rounded),
                      ),
                      onChanged: (_) => _saveFields(appState),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _contactNameCtrl,
                            onTapOutside: dismissKeyboard,
                            decoration: const InputDecoration(
                              labelText: 'Noodcontact buiten regio (naam)',
                              prefixIcon: Icon(Icons.person_rounded),
                            ),
                            onChanged: (_) => _saveFields(appState),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: _contactPhoneCtrl,
                            onTapOutside: dismissKeyboard,
                            keyboardType: TextInputType.phone,
                            decoration: const InputDecoration(
                              labelText: 'Telefoonnummer',
                              prefixIcon: Icon(Icons.phone_rounded),
                            ),
                            onChanged: (_) => _saveFields(appState),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _shutoffCtrl,
                      onTapOutside: dismissKeyboard,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText:
                            'Locatie meterkast, hoofdkraan water & gaskraan',
                        prefixIcon: Icon(Icons.build_rounded),
                      ),
                      onChanged: (_) => _saveFields(appState),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _medicalCtrl,
                      onTapOutside: dismissKeyboard,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Medicatie, allergieën, huisarts / apotheek',
                        prefixIcon: Icon(Icons.medical_information_rounded),
                      ),
                      onChanged: (_) => _saveFields(appState),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _neighborCtrl,
                      onTapOutside: dismissKeyboard,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Elkaar helpen: wie in je buurt heeft extra hulp nodig?',
                        prefixIcon: Icon(Icons.groups_rounded),
                      ),
                      onChanged: (_) => _saveFields(appState),
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: () {
                          dismissKeyboard();
                          _saveFields(appState, showToast: true);
                        },
                        icon: const Icon(Icons.save_rounded),
                        label: const Text('Noodplan opslaan op dit toestel'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
