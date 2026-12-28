import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/models/routing_models.dart';
import '../../../core/utils/external_launcher.dart';
import '../../../core/widgets/paraat_bottom_sheet.dart';
import '../../../core/widgets/paraat_common_widgets.dart';

/// Opent de uitklapbare Nederlandse ANWB-stappenlijst (ideaal om over te schrijven
/// op papier zodat de telefoon uit kan om batterij te besparen).
Future<void> showMapRouteStepsSheet(
  BuildContext context, {
  required ParaatDistanceEstimate estimate,
  required VoidCallback onOpenCompass,
}) {
  return showParaatModalBottomSheet<void>(
    context: context,
    builder: (sheetCtx) {
      final theme = Theme.of(sheetCtx);
      final scheme = theme.colorScheme;
      final steps = estimate.steps;

      String buildPlainTextSummary() {
        final buf = StringBuffer()
          ..writeln(
            'PARAAT Route (${estimate.mode.label}): '
            '${estimate.fromLabel} → ${estimate.toLabel}',
          )
          ..writeln(
            'Afstand: ${estimate.estimatedRoadDistanceLabel} • '
            'Duur: ${estimate.durationLabel}',
          )
          ..writeln();
        for (var i = 0; i < steps.length; i++) {
          final s = steps[i];
          final dist = s.distanceMeters >= 5 ? ' (${s.distanceLabel})' : '';
          buf.writeln('${i + 1}. ${s.instruction}$dist');
        }
        return buf.toString().trim();
      }

      return ParaatBottomSheetFrame(
        icon: Icons.format_list_numbered_rounded,
        title: 'Routebeschrijving (${estimate.mode.label})',
        subtitle:
            '${estimate.fromLabel} → ${estimate.toLabel} • '
            '${estimate.estimatedRoadDistanceLabel} (${estimate.durationLabel})',
        body: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Batterijbesparingstip (overschrijven op papier)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: scheme.primaryContainer.withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: scheme.primary.withValues(alpha: 0.35),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.battery_saver_rounded,
                    size: 20,
                    color: scheme.primary,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Batterijtip: schrijf deze stappen over op papier en zet je telefoon uit, of gebruik onderweg het Noodkompas.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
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
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              )
            else
              for (var i = 0; i < steps.length; i++) ...[
                _RouteStepTile(index: i, step: steps[i]),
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
                  showParaatSnackBar(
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

class _RouteStepTile extends StatelessWidget {
  const _RouteStepTile({required this.index, required this.step});

  final int index;
  final ParaatRouteStep step;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return ListTile(
      dense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      leading: CircleAvatar(
        radius: 17,
        backgroundColor: scheme.surfaceContainerHigh,
        foregroundColor: scheme.primary,
        child: Icon(step.icon, size: 19),
      ),
      title: Text(
        '${index + 1}. ${step.instruction}',
        style: theme.textTheme.bodyMedium?.copyWith(
          fontWeight: FontWeight.w700,
        ),
      ),
      subtitle: step.roadName.isNotEmpty
          ? Text(
              step.roadName,
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            )
          : null,
      trailing: step.distanceMeters >= 5
          ? Text(
              step.distanceLabel,
              style: theme.textTheme.labelMedium?.copyWith(
                color: scheme.primary,
                fontWeight: FontWeight.w800,
              ),
            )
          : null,
    );
  }
}
