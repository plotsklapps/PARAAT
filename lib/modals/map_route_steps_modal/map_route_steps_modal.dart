import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../constants/app_constants.dart';
import '../../models/routing_models.dart';
import '../../utils/external_launcher.dart';
import '../../utils/ui_helpers.dart';
import '../ikredme_bottom_sheet.dart';
import 'widgets/route_step_tile.dart';

/// Opent de "ANWB-stappenlijst" als modal bottom sheet, zodat gebruikers een
/// route stap voor stap kunnen nalezen of overschrijven op papier om batterij
/// te besparen, direct het Noodkompas kunnen openen of extern kunnen navigeren.
Future<void> showMapRouteStepsModal(
  BuildContext context, {
  required IkRedMeDistanceEstimate estimate,
  required VoidCallback onOpenCompass,
}) {
  final steps = estimate.steps;

  String buildPlainTextSummary() {
    final buf = StringBuffer()
      ..writeln('${IkRedMeConstants.appName} Route (${estimate.mode.label})')
      ..writeln('Van: ${estimate.fromLabel}')
      ..writeln('Naar: ${estimate.toLabel}')
      ..writeln(
        'Afstand: ${estimate.estimatedRoadDistanceLabel} • '
        'Tijd: ${estimate.durationLabel}',
      )
      ..writeln();
    for (var i = 0; i < steps.length; i++) {
      final s = steps[i];
      final dist = s.distanceMeters >= 5 ? ' (${s.distanceLabel})' : '';
      buf.writeln('${i + 1}. ${s.instruction}$dist');
    }
    return buf.toString().trim();
  }

  return showIkRedMeModalBottomSheet<void>(
    context: context,
    builder: (sheetCtx) {
      final theme = Theme.of(sheetCtx);
      final scheme = theme.colorScheme;
      return IkRedMeBottomSheetFrame(
        icon: Icons.format_list_numbered_rounded,
        title: 'Routebeschrijving (${estimate.mode.label})',
        subtitle:
            '${estimate.fromLabel} → ${estimate.toLabel} • '
            '${estimate.estimatedRoadDistanceLabel} (${estimate.durationLabel})',
        body: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card.filled(
              margin: EdgeInsets.zero,
              color: scheme.primaryContainer.withValues(alpha: 0.35),
              child: ListTile(
                dense: true,
                leading: Icon(
                  Icons.battery_saver_rounded,
                  color: scheme.primary,
                ),
                title: Text(
                  'Batterijtip: schrijf deze stappen over op papier en zet je telefoon uit, of gebruik onderweg het Noodkompas.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            if (steps.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Text(
                  'Geen straatstappen beschikbaar (offline schatting). '
                  'Gebruik het Noodkompas en loop richting ${estimate.compassDirection} '
                  '(${estimate.directDistanceLabel}).',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium,
                ),
              )
            else
              for (var i = 0; i < steps.length; i++) ...[
                RouteStepTile(index: i, step: steps[i]),
                if (i < steps.length - 1) const Divider(height: 1),
              ],
          ],
        ),
        footer: Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: () {
                  Navigator.of(sheetCtx).pop();
                  onOpenCompass();
                },
                icon: const Icon(Icons.explore_rounded, size: 18),
                label: const Text('Noodkompas'),
              ),
            ),
            if (steps.isNotEmpty) ...[
              const SizedBox(width: 8),
              IconButton.outlined(
                tooltip: 'Kopieer stappenlijst',
                onPressed: () {
                  unawaited(
                    Clipboard.setData(
                      ClipboardData(text: buildPlainTextSummary()),
                    ),
                  );
                  showIkRedMeSnackBar(
                    sheetCtx,
                    'Routebeschrijving gekopieerd naar klembord.',
                  );
                },
                icon: const Icon(Icons.copy_rounded, size: 20),
              ),
            ],
            const SizedBox(width: 8),
            IconButton.outlined(
              tooltip: 'Open in eigen navigatie-app',
              onPressed: () => launchExternalNavigation(
                sheetCtx,
                lat: estimate.destination.latitude,
                lng: estimate.destination.longitude,
                label: estimate.toLabel,
              ),
              icon: const Icon(Icons.open_in_new_rounded, size: 20),
            ),
          ],
        ),
      );
    },
  );
}
