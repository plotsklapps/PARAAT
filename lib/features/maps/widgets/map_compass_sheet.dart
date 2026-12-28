import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:material_ui/material_ui.dart';

import '../../../core/services/compass_service.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/paraat_bottom_sheet.dart';
import '../../../core/widgets/paraat_common_widgets.dart';

/// Live momentopname van het kompas, GPS en eventuele bestemming B voor het grote kompasscherm.
class ParaatCompassSnapshot {
  const ParaatCompassSnapshot({
    this.deviceHeadingDegrees,
    this.mapRotationDegrees = 0,
    this.gpsPosition,
    this.gpsAccuracyMeters,
    this.locatingGps = false,
    this.trackingGps = false,
    this.gpsStatusMessage,
    this.targetLabel,
    this.targetBearingDegrees,
    this.targetDistanceMeters,
  });

  final double? deviceHeadingDegrees;
  final double mapRotationDegrees;
  final LatLng? gpsPosition;
  final double? gpsAccuracyMeters;
  final bool locatingGps;
  final bool trackingGps;
  final String? gpsStatusMessage;
  final String? targetLabel;
  final double? targetBearingDegrees;
  final double? targetDistanceMeters;
}

/// Opent het grote, losse Noodkompas als `ModalBottomSheet` (eenvoudig omhoog/omlaag te sliden).
Future<void> showMapCompassSheet(
  BuildContext context, {
  required ValueListenable<ParaatCompassSnapshot> stateListenable,
  required VoidCallback onStartGps,
  required VoidCallback onResetMapNorth,
}) {
  return showParaatModalBottomSheet<void>(
    context: context,
    builder: (sheetCtx) => _MapCompassSheetBody(
      stateListenable: stateListenable,
      onStartGps: onStartGps,
      onResetMapNorth: onResetMapNorth,
    ),
  );
}

class _MapCompassSheetBody extends StatelessWidget {
  const _MapCompassSheetBody({
    required this.stateListenable,
    required this.onStartGps,
    required this.onResetMapNorth,
  });

  final ValueListenable<ParaatCompassSnapshot> stateListenable;
  final VoidCallback onStartGps;
  final VoidCallback onResetMapNorth;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return ValueListenableBuilder<ParaatCompassSnapshot>(
      valueListenable: stateListenable,
      builder: (context, state, _) {
        final heading = state.deviceHeadingDegrees;
        final targetBearing = state.targetBearingDegrees;
        final targetDistance = state.targetDistanceMeters;
        final hasTarget = targetBearing != null && targetDistance != null;
        final onCourse =
            heading != null &&
            targetBearing != null &&
            isHeadingOnCourse(heading, targetBearing);

        final turnDelta = (heading != null && targetBearing != null)
            ? shortestAngleDelta(heading, targetBearing)
            : null;

        final northAngleDeg = heading != null
            ? -heading
            : state.mapRotationDegrees;
        final targetRelativeDeg = targetBearing != null
            ? (heading != null
                  ? targetBearing - heading
                  : targetBearing + state.mapRotationDegrees)
            : null;

        final showFooter =
            !state.trackingGps || state.mapRotationDegrees.abs() > 0.5;

        return ParaatBottomSheetFrame(
          icon: Icons.explore_rounded,
          title: 'Noodkompas',
          subtitle:
              'Telefoon in de hand • Volg de groene rand (batterijzuinig)',
          footer: showFooter
              ? Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    if (!state.trackingGps)
                      FilledButton.icon(
                        onPressed: state.locatingGps ? null : onStartGps,
                        icon: state.locatingGps
                            ? const ParaatButtonSpinner(size: 18)
                            : const Icon(Icons.my_location_rounded, size: 18),
                        label: Text(
                          state.locatingGps
                              ? 'GPS-locatie ophalen...'
                              : 'Waar ben ik nu? (GPS aan)',
                        ),
                      ),
                    if (state.mapRotationDegrees.abs() > 0.5)
                      OutlinedButton.icon(
                        onPressed: onResetMapNorth,
                        icon: const Icon(Icons.explore_outlined, size: 18),
                        label: const Text('Kaart op Noord zetten'),
                      ),
                  ],
                )
              : null,
          body: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Grote kompasroos met groene rand bij "Op koers" en oranje doelbolletje
              AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: onCourse
                      ? const Color(0xFF43A047).withValues(alpha: 0.14)
                      : scheme.surfaceContainerHigh,
                  border: Border.all(
                    color: onCourse
                        ? const Color(0xFF43A047)
                        : scheme.outlineVariant,
                    width: onCourse ? 4 : 2,
                  ),
                ),
                child: SizedBox(
                  width: 236,
                  height: 236,
                  child: CustomPaint(
                    painter: _FullCompassDialPainter(
                      northAngleRad: northAngleDeg * math.pi / 180.0,
                      targetAngleRad: targetRelativeDeg == null
                          ? null
                          : targetRelativeDeg * math.pi / 180.0,
                      ringColor: scheme.outline,
                      tickColor: scheme.onSurfaceVariant,
                      labelColor: scheme.onSurface,
                      accentColor: scheme.primary,
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 16),

              // Grote leesbare graden & windrichting
              Text(
                heading != null
                    ? '${heading.round().toString().padLeft(3, '0')}° ${compassDirectionDutch(heading)}'
                    : 'Noord (0°)',
                style: theme.textTheme.displaySmall?.copyWith(
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.0,
                ),
              ),
              Text(
                heading != null ? compassDirectionFullDutch(heading) : 'Rode naald = Noord • Beweeg op een toestel met kompassensor',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
              ),

              const SizedBox(height: 16),

              // Doel-koerskaart (wanneer bestemming B actief is)
              if (hasTarget)
                Card(
                  color: onCourse
                      ? const Color(0xFF2E7D32).withValues(alpha: 0.22)
                      : scheme.surfaceContainerHigh,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: BorderSide(
                      color: onCourse
                          ? const Color(0xFF43A047)
                          : scheme.primary.withValues(alpha: 0.5),
                      width: onCourse ? 2 : 1,
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color:
                                (onCourse
                                        ? const Color(0xFF43A047)
                                        : scheme.primary)
                                    .withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            onCourse
                                ? Icons.check_circle_rounded
                                : (turnDelta != null && turnDelta > 0
                                      ? Icons.turn_right_rounded
                                      : Icons.turn_left_rounded),
                            color: onCourse
                                ? const Color(0xFF66BB6A)
                                : scheme.primary,
                            size: 26,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                onCourse
                                    ? 'OP KOERS — Loop rechtdoor'
                                    : (turnDelta != null
                                          ? (turnDelta > 0
                                                ? 'Draai ${turnDelta.round()}° naar rechts'
                                                : 'Draai ${turnDelta.abs().round()}° naar links')
                                          : 'Richting ${compassDirectionFullDutch(targetBearing)}'),
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  color: onCourse
                                      ? const Color(0xFF66BB6A)
                                      : null,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${state.targetLabel ?? 'Bestemming B'} • '
                                '${formatDistanceMeters(targetDistance)} '
                                '(${targetBearing.round()}° ${compassDirectionDutch(targetBearing)})',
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
                )
              else
                Card(
                  color: scheme.surfaceContainerHigh,
                  child: ListTile(
                    leading: state.locatingGps
                        ? ParaatButtonSpinner(size: 22, color: scheme.primary)
                        : Icon(
                            state.gpsPosition != null
                                ? Icons.gps_fixed_rounded
                                : Icons.location_searching_rounded,
                            color: scheme.primary,
                          ),
                    title: Text(
                      state.locatingGps
                          ? 'GPS-locatie ophalen...'
                          : (state.gpsPosition != null
                                ? '${state.gpsPosition!.latitude.toStringAsFixed(5)}° N, '
                                      '${state.gpsPosition!.longitude.toStringAsFixed(5)}° O'
                                : 'Geen actieve GPS-positie'),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      state.locatingGps
                          ? 'Even geduld, we zoeken je huidige positie via GPS...'
                          : (state.gpsPosition != null
                                ? 'Kies een noodlocatie of bestemming B op de kaart om het oranje doelbolletje te tonen.'
                                      '${state.gpsAccuracyMeters != null ? ' (±${state.gpsAccuracyMeters!.round()} m)' : ''}'
                                : 'Zet live GPS aan om je coördinaten en richting naar noodlocaties te zien.'),
                    ),
                  ),
                ),

              if (state.gpsStatusMessage != null && !state.locatingGps) ...[
                const SizedBox(height: 10),
                Card(
                  color: scheme.errorContainer.withValues(alpha: 0.45),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        Icon(
                          Icons.info_outline_rounded,
                          size: 18,
                          color: scheme.onErrorContainer,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            state.gpsStatusMessage!,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onErrorContainer,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],

              const SizedBox(height: 12),
              Text(
                'Tip: beweeg je telefoon in een liggende 8-vorm om het magnetisch kompas te kalibreren.',
                textAlign: TextAlign.center,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _FullCompassDialPainter extends CustomPainter {
  const _FullCompassDialPainter({
    required this.northAngleRad,
    required this.targetAngleRad,
    required this.ringColor,
    required this.tickColor,
    required this.labelColor,
    required this.accentColor,
  });

  final double northAngleRad;
  final double? targetAngleRad;
  final Color ringColor;
  final Color tickColor;
  final Color labelColor;
  final Color accentColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 6;

    // Buitenring
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = ringColor.withValues(alpha: 0.5)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );

    // Vaste kijkrichting-driehoek op 12 uur (bovenkant telefoon)
    final topIndicator = Path()
      ..moveTo(center.dx, center.dy - radius - 6)
      ..lineTo(center.dx - 6, center.dy - radius + 5)
      ..lineTo(center.dx + 6, center.dy - radius + 5)
      ..close();
    canvas.drawPath(topIndicator, Paint()..color = accentColor);

    // Draaiende gradenring + windstreken + kompasnaald
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(northAngleRad);

    for (var deg = 0; deg < 360; deg += 5) {
      final rad = deg * math.pi / 180.0;
      final isCardinal = deg % 90 == 0;
      final isMajor = deg % 30 == 0;
      final tickLen = isCardinal ? 12.0 : (isMajor ? 9.0 : 5.0);
      final dx = math.sin(rad);
      final dy = -math.cos(rad);
      canvas.drawLine(
        Offset(dx * (radius - tickLen), dy * (radius - tickLen)),
        Offset(dx * radius, dy * radius),
        Paint()
          ..color = deg == 0
              ? const Color(0xFFE53935)
              : tickColor.withValues(alpha: isMajor ? 0.85 : 0.35)
          ..strokeWidth = isCardinal ? 2.4 : (isMajor ? 1.6 : 1.0),
      );
    }

    // Windstreken N / O / Z / W en NO / ZO / ZW / NW
    const labels = <(int, String, bool)>[
      (0, 'N', true),
      (45, 'NO', false),
      (90, 'O', true),
      (135, 'ZO', false),
      (180, 'Z', true),
      (225, 'ZW', false),
      (270, 'W', true),
      (315, 'NW', false),
    ];
    for (final (deg, text, isCardinal) in labels) {
      final rad = deg * math.pi / 180.0;
      final dist = radius - 26;
      final offset = Offset(math.sin(rad) * dist, -math.cos(rad) * dist);
      final tp = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(
            color: deg == 0
                ? const Color(0xFFE53935)
                : (isCardinal ? labelColor : tickColor),
            fontSize: isCardinal ? 16 : 11,
            fontWeight: isCardinal ? FontWeight.w900 : FontWeight.w700,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(
        canvas,
        Offset(offset.dx - tp.width / 2, offset.dy - tp.height / 2),
      );
    }

    // Rode Noord-naald
    final northNeedle = Path()
      ..moveTo(0, -(radius - 46))
      ..lineTo(-9, 0)
      ..lineTo(9, 0)
      ..close();
    canvas.drawPath(northNeedle, Paint()..color = const Color(0xFFE53935));

    // Grijze Zuid-naald
    final southNeedle = Path()
      ..moveTo(0, radius - 46)
      ..lineTo(-8, 0)
      ..lineTo(8, 0)
      ..close();
    canvas.drawPath(
      southNeedle,
      Paint()..color = tickColor.withValues(alpha: 0.55),
    );

    canvas.restore();

    // Oranje doelbolletje op de rand van de kompasring (bestemming B)
    if (targetAngleRad != null) {
      final dx = math.sin(targetAngleRad!) * (radius - 1);
      final dy = -math.cos(targetAngleRad!) * (radius - 1);
      final pos = Offset(center.dx + dx, center.dy + dy);
      canvas.drawCircle(pos, 9.5, Paint()..color = accentColor);
      canvas.drawCircle(
        pos,
        9.5,
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4,
      );
    }

    // Middelpunt
    canvas.drawCircle(center, 6.0, Paint()..color = labelColor);
    canvas.drawCircle(center, 2.5, Paint()..color = accentColor);
  }

  @override
  bool shouldRepaint(covariant _FullCompassDialPainter oldDelegate) {
    return oldDelegate.northAngleRad != northAngleRad ||
        oldDelegate.targetAngleRad != targetAngleRad ||
        oldDelegate.ringColor != ringColor ||
        oldDelegate.accentColor != accentColor;
  }
}
