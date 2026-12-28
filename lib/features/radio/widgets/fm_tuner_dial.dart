import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/data/nl_radio_stations.dart';
import '../../../core/services/emergency_radio_controller.dart';
import '../../../core/widgets/paraat_common_widgets.dart';

/// Interactieve FM-schaalverdeling (87.5 – 108.0 MHz) met draaiknop en
/// scan-knoppen (`<<` / `>>`) in een tastbare noodradio-interface.
class FmTunerPanel extends StatefulWidget {
  const FmTunerPanel({
    super.key,
    required this.station,
    required this.frequencyMhz,
    required this.status,
    required this.isFavorite,
    required this.isOffline,
    required this.onPreviewFrequency,
    required this.onCommitFrequency,
    required this.onScanStep,
    required this.onTogglePlayPause,
    required this.onStop,
    required this.onToggleFavorite,
  });

  final EmergencyRadioStation station;
  final double frequencyMhz;
  final RadioPlaybackStatus status;
  final bool isFavorite;
  final bool isOffline;
  final ValueChanged<double> onPreviewFrequency;
  final ValueChanged<double> onCommitFrequency;
  final ValueChanged<int> onScanStep;
  final VoidCallback onTogglePlayPause;
  final VoidCallback onStop;
  final VoidCallback onToggleFavorite;

  @override
  State<FmTunerPanel> createState() => _FmTunerPanelState();
}

class _FmTunerPanelState extends State<FmTunerPanel> {
  String? _lastSnappedId;
  double? _lastDragAngle;

  void _updateFrequencyFromDelta(double deltaMhz) {
    final next = (widget.frequencyMhz + deltaMhz).clamp(
      ParaatRadioStations.minFmMhz,
      ParaatRadioStations.maxFmMhz,
    );
    final nearest = ParaatRadioStations.nearestOnFmBand(next);
    if ((nearest.primaryFmMhz! - next).abs() <= 0.25 &&
        nearest.id != _lastSnappedId) {
      _lastSnappedId = nearest.id;
      HapticFeedback.selectionClick();
    }
    widget.onPreviewFrequency(next);
  }

  void _handleScalePosition(double localX, double width) {
    if (width <= 0) return;
    final fraction = (localX / width).clamp(0.0, 1.0);
    final mhz =
        ParaatRadioStations.minFmMhz +
        fraction *
            (ParaatRadioStations.maxFmMhz - ParaatRadioStations.minFmMhz);
    final nearest = ParaatRadioStations.nearestOnFmBand(mhz);
    if ((nearest.primaryFmMhz! - mhz).abs() <= 0.25 &&
        nearest.id != _lastSnappedId) {
      _lastSnappedId = nearest.id;
      HapticFeedback.selectionClick();
    }
    widget.onPreviewFrequency(mhz);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isPlaying = widget.status == RadioPlaybackStatus.playing;
    final isConnecting = widget.status == RadioPlaybackStatus.connecting;
    final isActive = widget.status != RadioPlaybackStatus.idle;
    final previewNearest = ParaatRadioStations.nearestOnFmBand(
      widget.frequencyMhz,
    );

    final successColor = paraatSuccessColor(scheme);
    final statusColor = widget.isOffline
        ? scheme.error
        : (isPlaying
              ? successColor
              : (isConnecting ? scheme.primary : scheme.outline));
    final statusLabel = widget.isOffline
        ? 'OFFLINE'
        : switch (widget.status) {
            RadioPlaybackStatus.playing => 'LIVE',
            RadioPlaybackStatus.connecting => 'VERBINDEN...',
            RadioPlaybackStatus.paused => 'GEPAUZEERD',
            RadioPlaybackStatus.error => 'NIET BEREIKBAAR',
            RadioPlaybackStatus.idle => 'GEREED',
          };

    return Card(
      color: scheme.surfaceContainerHigh,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Digitaal display bovenaan
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerLowest,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: isPlaying
                      ? successColor.withValues(alpha: 0.6)
                      : scheme.outlineVariant,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: statusColor.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (isConnecting)
                              const ParaatButtonSpinner(size: 10)
                            else
                              Container(
                                width: 7,
                                height: 7,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: statusColor,
                                ),
                              ),
                            const SizedBox(width: 6),
                            Text(
                              statusLabel,
                              style: theme.textTheme.labelSmall?.copyWith(
                                fontWeight: FontWeight.w800,
                                color: statusColor,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          widget.station.region,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        tooltip: widget.isFavorite
                            ? 'Verwijderen uit favorieten'
                            : 'Opslaan in favorieten (max. ${ParaatRadioStations.maxFavorites})',
                        onPressed: widget.onToggleFavorite,
                        icon: Icon(
                          widget.isFavorite
                              ? Icons.star_rounded
                              : Icons.star_outline_rounded,
                          color: widget.isFavorite
                              ? scheme.secondary
                              : scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Expanded(
                        child: Text(
                          widget.station.name,
                          style: theme.textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                      Text(
                        widget.station.primaryFmMhz != null
                            ? '${widget.frequencyMhz.toStringAsFixed(1)} MHz'
                            : 'DAB+',
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: scheme.primary,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'FM: ${widget.station.fmSummary} • ${widget.station.dabLabel}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  if (widget.station.cities.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      'Gebied: ${widget.station.cities}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ],
              ),
            ),

            const SizedBox(height: 14),

            // FM-frequentiebalk (sleepbaar)
            LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.maxWidth;
                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapDown: (d) =>
                      _handleScalePosition(d.localPosition.dx, width),
                  onTapUp: (_) => widget.onCommitFrequency(widget.frequencyMhz),
                  onHorizontalDragUpdate: (d) =>
                      _handleScalePosition(d.localPosition.dx, width),
                  onHorizontalDragEnd: (_) =>
                      widget.onCommitFrequency(widget.frequencyMhz),
                  child: Column(
                    children: [
                      SizedBox(
                        height: 54,
                        width: double.infinity,
                        child: CustomPaint(
                          painter: _FmScalePainter(
                            frequencyMhz: widget.frequencyMhz,
                            stations: ParaatRadioStations.fmTunerStations,
                            tickColor: scheme.onSurfaceVariant,
                            markerColor: successColor,
                            needleColor: scheme.error,
                            labelStyle:
                                theme.textTheme.labelSmall?.copyWith(
                                  fontSize: 10,
                                  color: scheme.onSurfaceVariant,
                                ) ??
                                const TextStyle(fontSize: 10),
                          ),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Afgestemd bij: ${previewNearest.name} (${previewNearest.primaryFmMhz!.toStringAsFixed(1)} MHz)',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),

            const SizedBox(height: 14),

            // Bedieningsrij: Scan << • Zelfdraaiknop • Play/Pause + Stop • Scan >>
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton.filledTonal(
                  tooltip: 'Vorige rampenzender',
                  onPressed: () => widget.onScanStep(-1),
                  icon: const Icon(Icons.fast_rewind_rounded),
                ),

                // Zelfdraaiknop (rotary FM-tuning knob)
                Tooltip(
                  message: 'Draai om een Nederlandse rampenzender te kiezen',
                  child: GestureDetector(
                    onPanStart: (details) {
                      const center = Offset(40, 40);
                      final v = details.localPosition - center;
                      _lastDragAngle = math.atan2(v.dy, v.dx);
                    },
                    onPanUpdate: (details) {
                      const center = Offset(40, 40);
                      final v = details.localPosition - center;
                      final angle = math.atan2(v.dy, v.dx);
                      if (_lastDragAngle != null) {
                        var diff = angle - _lastDragAngle!;
                        if (diff > math.pi) diff -= 2 * math.pi;
                        if (diff < -math.pi) diff += 2 * math.pi;
                        _updateFrequencyFromDelta(diff * 2.4);
                      }
                      _lastDragAngle = angle;
                    },
                    onPanEnd: (_) {
                      _lastDragAngle = null;
                      widget.onCommitFrequency(widget.frequencyMhz);
                    },
                    child: SizedBox(
                      width: 80,
                      height: 80,
                      child: CustomPaint(
                        painter: _RotaryKnobPainter(
                          normalizedValue:
                              (widget.frequencyMhz -
                                  ParaatRadioStations.minFmMhz) /
                              (ParaatRadioStations.maxFmMhz -
                                  ParaatRadioStations.minFmMhz),
                          outerColor: scheme.surfaceContainerHighest,
                          innerColor: scheme.surfaceContainer,
                          borderColor: scheme.outline,
                          indicatorColor: scheme.primary,
                        ),
                      ),
                    ),
                  ),
                ),

                // Play/Pause + optionele Stop
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    FilledButton.icon(
                      onPressed: isConnecting ? null : widget.onTogglePlayPause,
                      icon: isConnecting
                          ? ParaatButtonSpinner(
                              size: 18,
                              color: scheme.onPrimary,
                            )
                          : Icon(
                              isPlaying
                                  ? Icons.pause_rounded
                                  : Icons.play_arrow_rounded,
                            ),
                      label: Text(
                        isConnecting
                            ? 'Laden...'
                            : (isPlaying ? 'Pauze' : 'Luister'),
                      ),
                    ),
                    if (isActive) ...[
                      const SizedBox(width: 6),
                      IconButton.outlined(
                        tooltip: 'Stop radio',
                        onPressed: widget.onStop,
                        icon: const Icon(Icons.stop_rounded),
                      ),
                    ],
                  ],
                ),

                IconButton.filledTonal(
                  tooltip: 'Volgende rampenzender',
                  onPressed: () => widget.onScanStep(1),
                  icon: const Icon(Icons.fast_forward_rounded),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _FmScalePainter extends CustomPainter {
  const _FmScalePainter({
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
        (mhz - ParaatRadioStations.minFmMhz) /
        (ParaatRadioStations.maxFmMhz - ParaatRadioStations.minFmMhz);
    return (t.clamp(0.0, 1.0)) * width;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final baselineY = size.height - 18;
    final axisPaint = Paint()
      ..color = tickColor.withValues(alpha: 0.45)
      ..strokeWidth = 1.2;

    // Horizontale basislijn
    canvas.drawLine(
      Offset(0, baselineY),
      Offset(size.width, baselineY),
      axisPaint,
    );

    // Maatstreepjes elke 0.5 MHz
    for (
      var mhz = ParaatRadioStations.minFmMhz;
      mhz <= ParaatRadioStations.maxFmMhz + 0.01;
      mhz += 0.5
    ) {
      final rounded = (mhz * 10).round();
      final isMajor = rounded % 20 == 0; // elke 2 MHz
      final isWhole = rounded % 10 == 0; // elke 1 MHz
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

    // Groene zenderstippen voor alle officiële NL FM-zenders
    final dotPaint = Paint()..color = markerColor;
    for (final s in stations) {
      final fm = s.primaryFmMhz;
      if (fm == null) continue;
      final x = _xForMhz(fm, size.width);
      canvas.drawCircle(Offset(x, baselineY - 21), 3.2, dotPaint);
    }

    // Rode afstemnaald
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
  bool shouldRepaint(covariant _FmScalePainter oldDelegate) {
    return oldDelegate.frequencyMhz != frequencyMhz ||
        oldDelegate.tickColor != tickColor ||
        oldDelegate.needleColor != needleColor;
  }
}

class _RotaryKnobPainter extends CustomPainter {
  const _RotaryKnobPainter({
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

    // Buitenring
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

    // Tactiele ribbels langs de rand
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

    // Binnenknop
    canvas.drawCircle(center, radius - 9, Paint()..color = innerColor);

    // Positie-indicator (wijzerstip op de knop)
    final dotOffset = Offset(
      center.dx + math.cos(angle) * (radius - 17),
      center.dy + math.sin(angle) * (radius - 17),
    );
    canvas.drawCircle(dotOffset, 4.5, Paint()..color = indicatorColor);
  }

  @override
  bool shouldRepaint(covariant _RotaryKnobPainter oldDelegate) {
    return oldDelegate.normalizedValue != normalizedValue ||
        oldDelegate.indicatorColor != indicatorColor;
  }
}
