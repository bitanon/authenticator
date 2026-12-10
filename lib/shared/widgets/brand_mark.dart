import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import '../theme/tokens.dart';

/// The Bitanon mark beside the app's name: the b on an amber disc, as the
/// app icon shows it at small sizes.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = IconSizes.md});

  final double size;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: theme.accentGradient,
        ),
        child: CustomPaint(
          painter: BrandMarkPainter(theme.onAccent, size * 0.64),
        ),
      ),
    );
  }
}

/// The b, [height] tall and centred in its box: a 1 with its flag fused to
/// a 0. The same shape as `bit_b` in the brand-assets skill's `shapes.py`,
/// which draws the app icon; change both together.
class BrandMarkPainter extends CustomPainter {
  BrandMarkPainter(this.color, this.height);

  final Color color;
  final double height;

  @override
  void paint(Canvas canvas, Size size) {
    final h = height;
    final stem = h * 0.16, radius = h * 0.35, ring = h * 0.15;
    final flag = stem * 1.05;
    final width = flag + stem / 2 + 2 * radius - ring / 2;
    final x = size.width / 2 + h * 0.02 - width / 2 + flag;
    final top = size.height / 2 - h / 2 - h * 0.015;
    final fill = Paint()..color = color;
    final line = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    canvas
      ..drawRRect(
        RRect.fromLTRBR(x, top, x + stem, top + h, Radius.circular(stem / 2)),
        fill,
      )
      ..drawLine(
        Offset(x + stem / 2, top + stem / 2),
        Offset(x + stem / 2 - flag, top + stem / 2 + flag * 0.8),
        line..strokeWidth = stem,
      )
      ..drawCircle(
        Offset(x + stem / 2 + radius - ring / 2, top + h - radius),
        radius - ring / 2,
        line
          ..strokeWidth = ring
          ..strokeCap = StrokeCap.butt,
      );
  }

  @override
  bool shouldRepaint(BrandMarkPainter old) =>
      old.color != color || old.height != height;
}
