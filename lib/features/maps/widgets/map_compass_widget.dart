import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/services/compass_service.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/paraat_common_widgets.dart';

/// Kompasroos-overlay op de kaart.
/// - Toont altijd het ware Noorden (houdt rekening met zowel telefoon-kompas als kaartrotatie).
/// - Toont graden + Nederlandse windrichting (bijv. `045° NO`) zodra kompas/GPS-koers beschikbaar is.
/// - Toont een doelmarker op de kompasring + resterende afstand wanneer een bestemming B gekozen is.
class MapCompassOverlay extends StatelessWidget {
  const MapCompassOverlay({
    super.key,
    required this.deviceHeadingDegrees,
    required this.mapRotationDegrees,
    required this.onTap,
    this.targetBearingDegrees,
    this.targetDistanceMeters,
  });

  /// Magnetische/GPS-koers van de gebruiker in graden (0° = Noord), of `null` indien onbekend.
  final double? deviceHeadingDegrees;

  /// Huidige rotatie van de kaart in graden (0° = Noord boven).
  final double mapRotationDegrees;

  /// Peiling vanaf huidige GPS-positie naar bestemming B (0° = Noord), indien actief.
  final double? targetBearingDegrees;

  /// Hemelsbrede resterende afstand vanaf huidige GPS-positie naar bestemming B.
  final double? targetDistanceMeters;

  final VoidCallback onTap;

  bool get _isOnCourse {
    if (deviceHeadingDegrees == null || targetBearingDegrees == null) {
      return false;
    }
    return isHeadingOnCourse(deviceHeadingDegrees!, targetBearingDegrees!);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final heading = deviceHeadingDegrees;
    final onCourse = _isOnCourse;

    // Als we de telefoonrichting weten, draait de roos t.o.v. de kijkrichting van de gebruiker
    // (zoals een echt fysiek kompas: bovenkant van het scherm = richting waar je heen kijkt).
    // Zonder kompassensor toont hij het Noorden t.o.v. de kaartrotatie.
    final northAngleDeg = heading != null ? -heading : mapRotationDegrees;

    final targetRelativeDeg = targetBearingDegrees != null
        ? (heading != null
              ? targetBearingDegrees! - heading
              : targetBearingDegrees! + mapRotationDegrees)
        : null;

    final headingText = heading != null
        ? '${heading.round().toString().padLeft(3, '0')}° ${compassDirectionDutch(heading)}'
        : (mapRotationDegrees.abs() > 1
              ? 'Kaart ${normalizeHeadingDegrees(mapRotationDegrees).round()}°'
              : 'Noodkompas');

    final hasTarget =
        targetBearingDegrees != null && targetDistanceMeters != null;
    final successColor = paraatSuccessColor(scheme);

    return Material(
      color: scheme.surfaceContainerLow.withValues(alpha: 0.95),
      elevation: 5,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: onCourse
                  ? successColor
                  : (hasTarget ? scheme.secondary : scheme.outlineVariant),
              width: (onCourse || hasTarget) ? 1.8 : 1,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 48,
                height: 48,
                child: CustomPaint(
                  painter: _CompassDialPainter(
                    northAngleRad: northAngleDeg * math.pi / 180.0,
                    targetAngleRad: targetRelativeDeg == null
                        ? null
                        : targetRelativeDeg * math.pi / 180.0,
                    ringColor: scheme.outline,
                    southNeedleColor: scheme.onSurfaceVariant,
                    labelColor: scheme.onSurface,
                    northColor: scheme.error,
                    accentColor: scheme.secondary,
                    markerBorderColor: scheme.surface,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    headingText,
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.2,
                    ),
                  ),
                  if (hasTarget)
                    Text(
                      onCourse
                          ? 'Op koers • ${formatDistanceMeters(targetDistanceMeters!)}'
                          : 'Doel: ${formatDistanceMeters(targetDistanceMeters!)} ${compassDirectionDutch(targetBearingDegrees!)}',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: onCourse ? successColor : scheme.secondary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  Text(
                    hasTarget
                        ? 'Tik: navigeer met kompas'
                        : 'Tik voor groot Noodkompas',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: hasTarget
                          ? scheme.onSurface
                          : scheme.onSurfaceVariant,
                      fontWeight: hasTarget ? FontWeight.w600 : null,
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 6),
              Icon(
                Icons.open_in_full_rounded,
                size: 14,
                color: scheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CompassDialPainter extends CustomPainter {
  const _CompassDialPainter({
    required this.northAngleRad,
    required this.targetAngleRad,
    required this.ringColor,
    required this.southNeedleColor,
    required this.labelColor,
    required this.northColor,
    required this.accentColor,
    required this.markerBorderColor,
  });

  final double northAngleRad;
  final double? targetAngleRad;
  final Color ringColor;
  final Color southNeedleColor;
  final Color labelColor;
  final Color northColor;
  final Color accentColor;
  final Color markerBorderColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 2;

    // Buitenring
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = ringColor.withValues(alpha: 0.45)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );

    // Kijkrichting-streepje vast bovenaan (12 uur = waar je telefoon heen wijst)
    canvas.drawLine(
      Offset(center.dx, center.dy - radius - 2),
      Offset(center.dx, center.dy - radius + 4),
      Paint()
        ..color = accentColor
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round,
    );

    // Draaiende naald + N-markering
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(northAngleRad);

    // Rode Noord-helft van de kompasnaald
    final northPath = Path()
      ..moveTo(0, -(radius - 7))
      ..lineTo(-4.5, 0)
      ..lineTo(4.5, 0)
      ..close();
    canvas.drawPath(northPath, Paint()..color = northColor);

    // Grijze Zuid-helft van de kompasnaald
    final southPath = Path()
      ..moveTo(0, radius - 9)
      ..lineTo(-4.0, 0)
      ..lineTo(4.0, 0)
      ..close();
    canvas.drawPath(
      southPath,
      Paint()..color = southNeedleColor.withValues(alpha: 0.65),
    );

    // Kleine streepjes voor O, Z, W
    final tickPaint = Paint()
      ..color = ringColor
      ..strokeWidth = 1.2;
    for (final angle in [math.pi / 2, math.pi, 3 * math.pi / 2]) {
      final dx = math.sin(angle);
      final dy = -math.cos(angle);
      canvas.drawLine(
        Offset(dx * (radius - 4), dy * (radius - 4)),
        Offset(dx * radius, dy * radius),
        tickPaint,
      );
    }

    // Letter 'N' bij Noord
    final textPainter = TextPainter(
      text: TextSpan(
        text: 'N',
        style: TextStyle(
          color: northColor,
          fontSize: 9,
          fontWeight: FontWeight.w900,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    textPainter.paint(canvas, Offset(-textPainter.width / 2, -(radius - 1)));

    canvas.restore();

    // Doel-indicator op de rand (wanneer bestemming B actief is)
    if (targetAngleRad != null) {
      final dx = math.sin(targetAngleRad!) * (radius - 1);
      final dy = -math.cos(targetAngleRad!) * (radius - 1);
      canvas.drawCircle(
        Offset(center.dx + dx, center.dy + dy),
        4.2,
        Paint()..color = accentColor,
      );
      canvas.drawCircle(
        Offset(center.dx + dx, center.dy + dy),
        4.2,
        Paint()
          ..color = markerBorderColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2,
      );
    }

    // Middelpunt
    canvas.drawCircle(center, 3.0, Paint()..color = labelColor);
  }

  @override
  bool shouldRepaint(covariant _CompassDialPainter oldDelegate) {
    return oldDelegate.northAngleRad != northAngleRad ||
        oldDelegate.targetAngleRad != targetAngleRad ||
        oldDelegate.ringColor != ringColor ||
        oldDelegate.accentColor != accentColor;
  }
}

/// Live GPS-marker op de kaart met optionele richtingskegel zodat je direct ziet
/// welke kant je op loopt of kijkt.
class LiveGpsMarkerWidget extends StatelessWidget {
  const LiveGpsMarkerWidget({super.key, this.headingDegrees});

  final double? headingDegrees;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      width: 56,
      height: 56,
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (headingDegrees != null)
            Transform.rotate(
              angle: headingDegrees! * math.pi / 180.0,
              child: CustomPaint(
                size: const Size(56, 56),
                painter: _HeadingConePainter(color: scheme.tertiary),
              ),
            ),
          Container(
            width: 22,
            height: 22,
            decoration: BoxDecoration(
              color: scheme.tertiary,
              shape: BoxShape.circle,
              border: Border.all(color: scheme.surface, width: 3),
              boxShadow: [
                BoxShadow(
                  color: scheme.shadow.withValues(alpha: 0.54),
                  blurRadius: 5,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HeadingConePainter extends CustomPainter {
  const _HeadingConePainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final rect = Rect.fromCircle(center: center, radius: size.width / 2);
    final paint = Paint()
      ..shader = RadialGradient(
        colors: [color.withValues(alpha: 0.72), color.withValues(alpha: 0.0)],
      ).createShader(rect);

    // Kegel naar boven (0° = Noord = -pi/2 in Canvas)
    canvas.drawArc(rect, -math.pi / 2 - 0.45, 0.90, true, paint);
  }

  @override
  bool shouldRepaint(covariant _HeadingConePainter oldDelegate) =>
      oldDelegate.color != color;
}
