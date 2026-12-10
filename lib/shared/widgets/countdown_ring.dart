import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// A ring of 30 segments around [child], lit for the [remaining] share of
/// the period. With [remaining] null, as for counter-based codes, every
/// segment stays unlit.
class CountdownRing extends StatelessWidget {
  const CountdownRing({
    super.key,
    required this.remaining,
    required this.child,
    this.size = 56,
    this.stroke = 3,
  });

  /// From 1 at the start of a period to 0 at its end.
  final double? remaining;
  final Widget child;
  final double size;
  final double stroke;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(
        painter: SegmentRingPainter(
          segments: 30,
          lit: switch (remaining) {
            final share? => (share * 30).ceil().clamp(0, 30),
            null => 0,
          },
          radius: size / 2 - stroke,
          stroke: stroke,
          litColor: theme.ring,
          color: theme.tick,
        ),
        child: Center(child: child),
      ),
    );
  }
}

/// Paints [segments] arcs around the center, starting at the top and going
/// clockwise. The first [lit] use [litColor].
class SegmentRingPainter extends CustomPainter {
  const SegmentRingPainter({
    required this.segments,
    required this.lit,
    required this.radius,
    required this.stroke,
    required this.litColor,
    required this.color,
    this.fill = 0.62,
  });

  final int segments;
  final int lit;
  final double radius;
  final double stroke;
  final Color litColor;
  final Color color;

  /// The share of each step the arc covers.
  final double fill;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromCircle(
      center: size.center(Offset.zero),
      radius: radius,
    );
    final step = 2 * math.pi / segments;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    for (var i = 0; i < segments; i++) {
      paint.color = i < lit ? litColor : color;
      final start = -math.pi / 2 + i * step - step * fill / 2;
      canvas.drawArc(rect, start, step * fill, false, paint);
    }
  }

  @override
  bool shouldRepaint(SegmentRingPainter old) =>
      old.lit != lit ||
      old.segments != segments ||
      old.radius != radius ||
      old.litColor != litColor ||
      old.color != color;
}
