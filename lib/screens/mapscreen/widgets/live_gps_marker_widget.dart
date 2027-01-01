import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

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
