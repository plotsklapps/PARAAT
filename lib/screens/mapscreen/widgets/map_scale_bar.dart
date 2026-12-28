import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../utils/formatters.dart';

/// Berekent een vloeiend meebewegende kaart-schaalbalk (1-2-5 reeks van 5 m
/// t/m 200 km) voor de gegeven breedtegraad en zoomfactor.
({double widthPx, String label}) computeMapScaleBar({
  required double latitude,
  required double zoom,
}) {
  final metersPerPixel =
      156543.03392 * math.cos(latitude * math.pi / 180.0) / math.pow(2.0, zoom);
  const candidatesMeters = <double>[
    5,
    10,
    20,
    50,
    100,
    200,
    500,
    1000,
    2000,
    5000,
    10000,
    20000,
    50000,
    100000,
    200000,
  ];
  for (final m in candidatesMeters) {
    final px = m / metersPerPixel;
    if (px >= 48 && px <= 130) {
      final label = m >= 1000 ? '${(m / 1000).round()} km' : '${m.round()} m';
      return (widthPx: px, label: label);
    }
  }
  return (widthPx: 80, label: formatDistanceMeters(80 * metersPerPixel));
}

class MapScaleBar extends StatelessWidget {
  const MapScaleBar({
    super.key,
    required this.label,
    required this.widthPx,
    required this.onTapAttribution,
  });

  final String label;
  final double widthPx;
  final VoidCallback onTapAttribution;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final barColor = scheme.onSurface.withValues(alpha: 0.85);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Card(
          margin: EdgeInsets.zero,
          elevation: 4,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    height: 1.1,
                  ),
                ),
                const SizedBox(height: 3),
                SizedBox(
                  width: widthPx,
                  height: 7,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      border: Border(
                        left: BorderSide(color: barColor, width: 2),
                        right: BorderSide(color: barColor, width: 2),
                        bottom: BorderSide(color: barColor, width: 2),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 6),
        Tooltip(
          message: 'Kaartlegenda & bronnen',
          child: Semantics(
            button: true,
            label: 'Kaartlegenda en licenties',
            child: Card(
              margin: EdgeInsets.zero,
              elevation: 4,
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onTapAttribution,
                child: const Padding(
                  padding: EdgeInsets.all(8),
                  child: Icon(Icons.copyright_rounded, size: 16),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
