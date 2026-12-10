import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../app_icons.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import 'countdown_ring.dart';

/// The unlock seal: the app icon's dial around an amber lock. Its ring
/// takes the vault's [color], and its face turns while [turning] is true,
/// for example while a passphrase is checked.
class VaultSeal extends StatelessWidget {
  const VaultSeal({
    super.key,
    required this.color,
    this.turning = false,
    this.size = 248,
  });

  final Color color;
  final bool turning;
  final double size;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final scale = size / 248;
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: size,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Positioned.fill(
              child: CustomPaint(painter: _BezelPainter(theme, scale)),
            ),
            AnimatedRotation(
              turns: turning ? 0.125 : 0,
              duration: Motion.of(context, Motion.slow),
              curve: Motion.curve,
              child: CustomPaint(
                size: Size.square(size),
                painter: _FacePainter(theme, color, scale),
              ),
            ),
            Container(
              width: 88 * scale,
              height: 88 * scale,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: theme.accentGradient,
                boxShadow: [
                  BoxShadow(
                    color: theme.fabGlow,
                    blurRadius: 40 * scale,
                    offset: Offset(0, 16 * scale),
                  ),
                ],
              ),
              child: Icon(
                AppIcon.lock.data,
                size: IconSizes.xl * scale,
                color: theme.onAccent,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

void _ticks(
  Canvas canvas,
  Offset center,
  int count,
  double from,
  double to,
  Paint paint,
) {
  for (var i = 0; i < count; i++) {
    final angle = -math.pi / 2 + i * 2 * math.pi / count;
    final direction = Offset(math.cos(angle), math.sin(angle));
    canvas.drawLine(center + direction * from, center + direction * to, paint);
  }
}

/// The fixed bezel: 60 minor ticks, a major one every five and the index
/// at the top.
class _BezelPainter extends CustomPainter {
  _BezelPainter(this.theme, this.scale);

  final AppTheme theme;
  final double scale;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final paint = Paint()..strokeCap = StrokeCap.round;
    _ticks(
      canvas,
      center,
      60,
      109 * scale,
      116 * scale,
      paint
        ..color = theme.tick
        ..strokeWidth = 1.5 * scale,
    );
    _ticks(
      canvas,
      center,
      12,
      104 * scale,
      116 * scale,
      paint
        ..color = theme.tickHi
        ..strokeWidth = 2 * scale,
    );
    _ticks(
      canvas,
      center,
      1,
      100 * scale,
      118 * scale,
      paint
        ..color = theme.ring
        ..strokeWidth = 3 * scale,
    );
  }

  @override
  bool shouldRepaint(_BezelPainter old) =>
      old.theme != theme || old.scale != scale;
}

/// The turning part: 24 segments in the vault's color around the face.
class _FacePainter extends CustomPainter {
  _FacePainter(this.theme, this.color, this.scale);

  final AppTheme theme;
  final Color color;
  final double scale;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    SegmentRingPainter(
      segments: 24,
      lit: 24,
      radius: 94 * scale,
      stroke: 9 * scale,
      litColor: color.withValues(alpha: 0.5),
      color: color,
    ).paint(canvas, size);
    canvas.drawCircle(center, 80 * scale, Paint()..color = theme.surface);
    canvas.drawCircle(
      center,
      80 * scale,
      Paint()
        ..color = theme.borderHi
        ..style = PaintingStyle.stroke
        ..strokeWidth = scale,
    );
    _ticks(
      canvas,
      center,
      12,
      64 * scale,
      70 * scale,
      Paint()
        ..color = theme.tick
        ..strokeWidth = 1.5 * scale
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_FacePainter old) =>
      old.theme != theme || old.color != color || old.scale != scale;
}
