import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../data/nl_radio_stations.dart';
import '../../../models/radio_station.dart';
import '../../../state/emergency_radio_controller.dart';
import '../../../utils/ui_helpers.dart';
import '../../../widgets/ikredme_button_spinner.dart';
import 'fm_dial_painter.dart';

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
      IkRedMeRadioStations.minFmMhz,
      IkRedMeRadioStations.maxFmMhz,
    );
    final nearest = IkRedMeRadioStations.nearestOnFmBand(next);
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
        IkRedMeRadioStations.minFmMhz +
        fraction *
            (IkRedMeRadioStations.maxFmMhz - IkRedMeRadioStations.minFmMhz);
    final nearest = IkRedMeRadioStations.nearestOnFmBand(mhz);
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
    final previewNearest = IkRedMeRadioStations.nearestOnFmBand(
      widget.frequencyMhz,
    );

    final successColor = ikRedMeSuccessColor(scheme);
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
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Digitaal display bovenaan
            Card.outlined(
              margin: EdgeInsets.zero,
              shape: isPlaying
                  ? RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: BorderSide(
                        color: successColor.withValues(alpha: 0.6),
                      ),
                    )
                  : null,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Chip(
                          visualDensity: VisualDensity.compact,
                          materialTapTargetSize:
                              MaterialTapTargetSize.shrinkWrap,
                          color: WidgetStatePropertyAll(
                            statusColor.withValues(alpha: 0.16),
                          ),
                          avatar: isConnecting
                              ? const IkRedMeButtonSpinner(size: 12)
                              : Icon(
                                  Icons.circle,
                                  size: 10,
                                  color: statusColor,
                                ),
                          label: Text(
                            statusLabel,
                            style: theme.textTheme.labelSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: statusColor,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            widget.station.region,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelSmall,
                          ),
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          tooltip: widget.isFavorite
                              ? 'Verwijderen uit favorieten'
                              : 'Opslaan in favorieten (max. ${IkRedMeRadioStations.maxFavorites})',
                          onPressed: widget.onToggleFavorite,
                          icon: Icon(
                            widget.isFavorite
                                ? Icons.star_rounded
                                : Icons.star_outline_rounded,
                            color: widget.isFavorite ? scheme.secondary : null,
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
                      style: theme.textTheme.bodySmall,
                    ),
                    if (widget.station.cities.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        'Gebied: ${widget.station.cities}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelSmall,
                      ),
                    ],
                  ],
                ),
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
                          painter: FmScalePainter(
                            frequencyMhz: widget.frequencyMhz,
                            stations: IkRedMeRadioStations.fmTunerStations,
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
                        style: theme.textTheme.labelSmall,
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
                        painter: RotaryKnobPainter(
                          normalizedValue:
                              (widget.frequencyMhz -
                                  IkRedMeRadioStations.minFmMhz) /
                              (IkRedMeRadioStations.maxFmMhz -
                                  IkRedMeRadioStations.minFmMhz),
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
                          ? IkRedMeButtonSpinner(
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
