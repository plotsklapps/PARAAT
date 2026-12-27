import 'package:material_ui/material_ui.dart';

import '../../app/app_state.dart';
import '../../core/data/nl_provinces.dart';
import '../../core/models/paraat_models.dart';
import '../guides/guide_reader_page.dart';

class NoodplanPage extends StatefulWidget {
  const NoodplanPage({super.key});

  @override
  State<NoodplanPage> createState() => _NoodplanPageState();
}

class _NoodplanPageState extends State<NoodplanPage> {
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
      final plan = ParaatScope.of(context).noodplan;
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
    ParaatAppState appState, {
    bool showToast = false,
  }) async {
    final updated = appState.noodplan.copyWith(
      localMeetingPoint: _localMeetCtrl.text.trim(),
      regionalMeetingPoint: _regionalMeetCtrl.text.trim(),
      emergencyContactName: _contactNameCtrl.text.trim(),
      emergencyContactPhone: _contactPhoneCtrl.text.trim(),
      utilityShutoffNotes: _shutoffCtrl.text.trim(),
      medicalNotes: _medicalCtrl.text.trim(),
      neighborHelpNotes: _neighborCtrl.text.trim(),
    );
    await appState.saveNoodplan(updated);
    if (showToast && mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text(
              'Mijn Noodplan lokaal opgeslagen (ook offline beschikbaar).',
            ),
          ),
        );
    }
  }

  String _formatDate(DateTime? dt) {
    if (dt == null) return 'Nog niet gecontroleerd';
    final d = dt.day.toString().padLeft(2, '0');
    final m = dt.month.toString().padLeft(2, '0');
    return '$d-$m-${dt.year}';
  }

  @override
  Widget build(BuildContext context) {
    final appState = ParaatScope.of(context);
    final plan = appState.noodplan;
    final provinceInfo = appState.selectedProvinceInfo;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    final checklistGuide = appState.manifest?.guides
        .cast<ParaatGuide?>()
        .firstWhere((g) => g?.id == 'nood-checklist', orElse: () => null);

    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 920),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
          children: [
            // Header
            Card(
              color: scheme.primary.withValues(alpha: 0.14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
                side: BorderSide(color: scheme.primary.withValues(alpha: 0.45)),
              ),
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.assignment_turned_in_rounded,
                          size: 30,
                          color: scheme.primary,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Mijn Noodplan (Denk vooruit)',
                            style: theme.textTheme.headlineSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Leg vooraf jouw provincie, noodpakket, verzamelpunten en afspraken vast. '
                      'Alles wordt veilig lokaal op dit toestel opgeslagen en is altijd offline raadpleegbaar.',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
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
                      label: const Text('Provincie in Nederland'),
                      leadingIcon: const Icon(Icons.location_on_rounded),
                      dropdownMenuEntries: [
                        for (final p in ParaatNetherlandsData.provinces)
                          DropdownMenuEntry(value: p.name, label: p.name),
                      ],
                      onSelected: (value) {
                        if (value != null) {
                          appState.saveNoodplan(plan.copyWith(province: value));
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: scheme.surfaceContainerHigh,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: scheme.outlineVariant),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.radio_rounded,
                            size: 30,
                            color: scheme.primary,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  provinceInfo.broadcaster,
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  provinceInfo.frequencies,
                                  style: theme.textTheme.bodyMedium,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Landelijke nieuwszender: NPO Radio 1',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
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
                          child: _CounterTile(
                            label: 'Volwassenen',
                            value: plan.adultsCount,
                            min: 1,
                            onChanged: (v) => appState.saveNoodplan(
                              plan.copyWith(adultsCount: v),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _CounterTile(
                            label: 'Kinderen',
                            value: plan.childrenCount,
                            min: 0,
                            onChanged: (v) => appState.saveNoodplan(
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
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: plan.isKitCheckOverdue
                            ? scheme.errorContainer.withValues(alpha: 0.35)
                            : Colors.green.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            plan.isKitCheckOverdue
                                ? Icons.schedule_rounded
                                : Icons.verified_rounded,
                            color: plan.isKitCheckOverdue
                                ? scheme.error
                                : Colors.greenAccent,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Laatste controle (elke 6 mnd aanbevolen): '
                              '${_formatDate(plan.lastKitCheckDate)}',
                              style: theme.textTheme.bodySmall?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: appState.markKitCheckedToday,
                            child: const Text('Gecontroleerd'),
                          ),
                        ],
                      ),
                    ),
                    if (checklistGuide != null) ...[
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: () {
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) =>
                                    GuideReaderPage(guide: checklistGuide),
                              ),
                            );
                          },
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
                        onPressed: () => _saveFields(appState, showToast: true),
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

class _CounterTile extends StatelessWidget {
  const _CounterTile({
    required this.label,
    required this.value,
    required this.min,
    required this.onChanged,
  });

  final String label;
  final int value;
  final int min;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: Theme.of(context).textTheme.labelMedium),
                Text(
                  '$value',
                  style: Theme.of(context).textTheme.titleLarge
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: value > min ? () => onChanged(value - 1) : null,
            icon: const Icon(Icons.remove_circle_outline_rounded),
          ),
          IconButton(
            onPressed: value < 20 ? () => onChanged(value + 1) : null,
            icon: const Icon(Icons.add_circle_outline_rounded),
          ),
        ],
      ),
    );
  }
}
