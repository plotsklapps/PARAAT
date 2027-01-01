import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../data/nl_radio_stations.dart';
import '../../../models/radio_station.dart';

/// CustomPainter voor de analoge FM-schaalverdeling (87.5 – 108.0 MHz) met
/// zendermarkeringen en afstemnaald.
class FmScalePainter extends CustomPainter {
  const FmScalePainter({
    required this.frequencyMhz,
    required this.stations,
    required this.tickColor,
    required this.markerColor,
    required this.needleColor,
    required this.labelStyle,
  });

  final double frequencyMhz;
  final List<EmergencyRadioStation> stations;
  final Color tickColor;
  final Color markerColor;
  final Color needleColor;
  final TextStyle labelStyle;

  double _xForMhz(double mhz, double width) {
    final t =
        (mhz - IkRedMeRadioStations.minFmMhz) /
        (IkRedMeRadioStations.maxFmMhz - IkRedMeRadioStations.minFmMhz);
    return (t.clamp(0.0, 1.0)) * width;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final baselineY = size.height - 18;
    final axisPaint = Paint()
      ..color = tickColor.withValues(alpha: 0.45)
      ..strokeWidth = 1.2;

    canvas.drawLine(
      Offset(0, baselineY),
      Offset(size.width, baselineY),
      axisPaint,
    );

    // Maatstreepjes elke 0.5 MHz
    for (
      var mhz = IkRedMeRadioStations.minFmMhz;
      mhz <= IkRedMeRadioStations.maxFmMhz + 0.01;
      mhz += 0.5
    ) {
      final rounded = (mhz * 10).round();
      final isMajor = rounded % 20 == 0;
      final isWhole = rounded % 10 == 0;
      final x = _xForMhz(mhz, size.width);
      final h = isMajor ? 14.0 : (isWhole ? 9.0 : 5.0);
      canvas.drawLine(
        Offset(x, baselineY - h),
        Offset(x, baselineY),
        Paint()
          ..color = tickColor.withValues(alpha: isMajor ? 0.85 : 0.4)
          ..strokeWidth = isMajor ? 1.5 : 1.0,
      );

      if (isMajor && rounded % 40 == 0) {
        final tp = TextPainter(
          text: TextSpan(text: '${mhz.round()}', style: labelStyle),
          textDirection: TextDirection.ltr,
        )..layout();
        final dx = (x - tp.width / 2).clamp(0.0, size.width - tp.width);
        tp.paint(canvas, Offset(dx, baselineY + 3));
      }
    }

    // Zenderstippen voor alle officiële NL FM-zenders
    final dotPaint = Paint()..color = markerColor;
    for (final s in stations) {
      final fm = s.primaryFmMhz;
      if (fm == null) continue;
      final x = _xForMhz(fm, size.width);
      canvas.drawCircle(Offset(x, baselineY - 21), 3.2, dotPaint);
    }

    // Afstemnaald
    final needleX = _xForMhz(frequencyMhz, size.width);
    final needlePaint = Paint()
      ..color = needleColor
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(needleX, 4),
      Offset(needleX, baselineY + 2),
      needlePaint,
    );
    canvas.drawCircle(Offset(needleX, 5), 3.8, Paint()..color = needleColor);
  }

  @override
  bool shouldRepaint(covariant FmScalePainter oldDelegate) {
    return oldDelegate.frequencyMhz != frequencyMhz ||
        oldDelegate.tickColor != tickColor ||
        oldDelegate.needleColor != needleColor;
  }
}

/// CustomPainter voor de draaibare FM-afstemknop met ribbels en positie-indicator.
class RotaryKnobPainter extends CustomPainter {
  const RotaryKnobPainter({
    required this.normalizedValue,
    required this.outerColor,
    required this.innerColor,
    required this.borderColor,
    required this.indicatorColor,
  });

  final double normalizedValue;
  final Color outerColor;
  final Color innerColor;
  final Color borderColor;
  final Color indicatorColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 4;

    canvas.drawCircle(center, radius, Paint()..color = outerColor);
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = borderColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );

    // Draaihoek: 270 graden bereik (-225° tot +45°)
    final angle =
        (-math.pi * 1.25) + normalizedValue.clamp(0.0, 1.0) * (math.pi * 1.5);

    final ridgePaint = Paint()
      ..color = borderColor.withValues(alpha: 0.45)
      ..strokeWidth = 1.5;
    for (var i = 0; i < 16; i++) {
      final a = angle + (i * math.pi * 2 / 16);
      final p1 = Offset(
        center.dx + math.cos(a) * (radius - 6),
        center.dy + math.sin(a) * (radius - 6),
      );
      final p2 = Offset(
        center.dx + math.cos(a) * (radius - 2),
        center.dy + math.sin(a) * (radius - 2),
      );
      canvas.drawLine(p1, p2, ridgePaint);
    }

    canvas.drawCircle(center, radius - 9, Paint()..color = innerColor);

    final dotOffset = Offset(
      center.dx + math.cos(angle) * (radius - 17),
      center.dy + math.sin(angle) * (radius - 17),
    );
    canvas.drawCircle(dotOffset, 4.5, Paint()..color = indicatorColor);
  }

  @override
  bool shouldRepaint(covariant RotaryKnobPainter oldDelegate) {
    return oldDelegate.normalizedValue != normalizedValue ||
        oldDelegate.indicatorColor != indicatorColor;
  }
}
