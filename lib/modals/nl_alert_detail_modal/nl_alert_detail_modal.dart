import 'dart:math' as math;

import 'package:latlong2/latlong.dart' show LatLng;
import 'package:material_ui/material_ui.dart';

import '../../data/nl_radio_stations.dart';
import '../../models/nl_alert.dart';
import '../../models/paraat_place.dart';
import '../../utils/formatters.dart';
import '../paraat_bottom_sheet.dart';
import 'widgets/meta_info_row.dart';

/// Opent een modal bottom sheet met de volledige details en chronologische
/// berichtketen (beginbericht, tussenberichten en eindbericht) van een NL-Alert.
Future<void> showNlAlertDetailModal(
  BuildContext context, {
  required NlAlertItem alert,
  required List<NlAlertItem> allAlerts,
  required List<ParaatPlace> places,
}) {
  final thread = NlAlertItem.buildIncidentThread(alert, allAlerts);
  final locationLabel = _resolveLocationLabel(alert.centerPoint, places);
  final now = DateTime.now();
  final isAnyActive = thread.any((item) => item.isActiveAt(now));

  final firstStart = thread
      .map((e) => e.startAt)
      .whereType<DateTime>()
      .fold<DateTime?>(
        null,
        (earliest, dt) =>
            earliest == null || dt.isBefore(earliest) ? dt : earliest,
      );
  final lastStop = thread
      .map((e) => e.stopAt)
      .whereType<DateTime>()
      .fold<DateTime?>(
        null,
        (latest, dt) => latest == null || dt.isAfter(latest) ? dt : latest,
      );

  final center = alert.centerPoint;

  return showParaatModalBottomSheet<void>(
    context: context,
    builder: (sheetCtx) {
      final theme = Theme.of(sheetCtx);
      final scheme = theme.colorScheme;

      return ParaatBottomSheetFrame(
        icon: Icons.campaign_rounded,
        title: locationLabel != null ? 'NL-Alert • $locationLabel' : 'NL-Alert',
        subtitle:
            '${isAnyActive ? 'Actief NL-Alert' : 'Afgelopen NL-Alert'}'
            '${thread.length > 1 ? ' • ${thread.length} berichten in tijdlijn' : ''}',
        body: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (locationLabel != null || center != null)
                      MetaInfoRow(
                        icon: Icons.location_on_rounded,
                        label: 'Locatie',
                        value: locationLabel ?? 'Gevarengebied op kaart',
                        subValue: center != null
                            ? '${center.latitude.toStringAsFixed(4)}° N, '
                                  '${center.longitude.toStringAsFixed(4)}° O'
                            : null,
                      ),
                    if (firstStart != null) ...[
                      if (locationLabel != null || center != null)
                        const SizedBox(height: 10),
                      MetaInfoRow(
                        icon: Icons.schedule_rounded,
                        label: 'Starttijd',
                        value: _formatFullDateTime(firstStart),
                      ),
                    ],
                    if (lastStop != null) ...[
                      const SizedBox(height: 10),
                      MetaInfoRow(
                        icon: Icons.event_available_rounded,
                        label: 'Eindtijd',
                        value: _formatFullDateTime(lastStop),
                      ),
                    ],
                  ],
                ),
              ),
            ),

            const SizedBox(height: 14),
            Text(
              thread.length > 1
                  ? 'Volledige meldingstijdlijn'
                  : 'Volledige melding',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),

            for (var i = 0; i < thread.length; i++) ...[
              Builder(
                builder: (_) {
                  final item = thread[i];
                  final active = item.isActiveAt(now);
                  final isSelected = item.id == alert.id;
                  final stepLabel = _stepBadgeLabel(
                    item: item,
                    index: i,
                    total: thread.length,
                    isActive: active,
                  );

                  return Card(
                    color: active
                        ? scheme.errorContainer.withValues(alpha: 0.5)
                        : null,
                    shape: isSelected && thread.length > 1
                        ? RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                            side: BorderSide(
                              color: active ? scheme.error : scheme.primary,
                              width: 1.5,
                            ),
                          )
                        : null,
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 8,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Chip(
                                visualDensity: VisualDensity.compact,
                                materialTapTargetSize:
                                    MaterialTapTargetSize.shrinkWrap,
                                color: active
                                    ? WidgetStatePropertyAll(scheme.error)
                                    : (item.isEndMessage
                                          ? WidgetStatePropertyAll(
                                              scheme.primaryContainer,
                                            )
                                          : null),
                                label: Text(
                                  stepLabel,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    fontWeight: FontWeight.w800,
                                    color: active
                                        ? scheme.onError
                                        : (item.isEndMessage
                                              ? scheme.onPrimaryContainer
                                              : null),
                                  ),
                                ),
                              ),
                              if (item.startAt != null)
                                Text(
                                  _formatFullDateTime(item.startAt!),
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                            ],
                          ),
                          if (item.stopAt != null) ...[
                            const SizedBox(height: 4),
                            Text(
                              'Geldig t/m ${_formatFullDateTime(item.stopAt!)}',
                              style: theme.textTheme.labelSmall,
                            ),
                          ],
                          const SizedBox(height: 8),
                          SelectableText(
                            item.dutchMessage,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              height: 1.45,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
              if (i < thread.length - 1) const SizedBox(height: 8),
            ],
          ],
        ),
      );
    },
  );
}

String _stepBadgeLabel({
  required NlAlertItem item,
  required int index,
  required int total,
  required bool isActive,
}) {
  if (isActive) return 'ACTIEF';
  if (item.isTestMessage) return 'TESTBERICHT';
  if (total == 1) return item.isEndMessage ? 'EINDBERICHT' : 'MELDING';
  if (index == 0) return 'BEGINBERICHT';
  if (index == total - 1 && item.isEndMessage) return 'EINDBERICHT';
  if (index == total - 1) return 'LAATSTE UPDATE';
  return 'UPDATE $index';
}

String _formatFullDateTime(DateTime dt) {
  final local = dt.toLocal();
  return '${formatDutchDate(local)} om ${formatHourMinute(local)}';
}

String? _resolveLocationLabel(LatLng? center, List<ParaatPlace> places) {
  if (center == null) return null;

  ParaatPlace? nearestPlace;
  var bestKm = double.infinity;
  final cosLat = math.cos(center.latitude * math.pi / 180.0);

  for (final place in places) {
    if (place.kind != 'stad' && place.kind != 'gemeentehuis') continue;
    final dLat = (place.lat - center.latitude) * 111.32;
    final dLng = (place.lng - center.longitude) * 111.32 * cosLat;
    final km = math.sqrt(dLat * dLat + dLng * dLng);
    if (km < bestKm) {
      bestKm = km;
      nearestPlace = place;
    }
  }

  final region = ParaatRadioStations.detectByLocation(
    center.latitude,
    center.longitude,
  );

  if (nearestPlace != null && bestKm <= 25) {
    final name = nearestPlace.name
        .replaceFirst(RegExp(r'^Gemeentehuis\s+', caseSensitive: false), '')
        .trim();
    final province = nearestPlace.region.isNotEmpty
        ? nearestPlace.region
        : region.provinceName;
    if (province.isNotEmpty && province != name) {
      return 'Omgeving $name ($province)';
    }
    return 'Omgeving $name';
  }

  return 'Omgeving ${region.nearestCity} (${region.provinceName})';
}
