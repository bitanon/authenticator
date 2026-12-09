import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../app/app.dart';
import '../../../shared/overlays.dart';
import '../../../shared/theme.dart';
import '../../../shared/util.dart';
import '../../../shared/widgets.dart';
import '../domain/account.dart';
import '../domain/totp.dart';

/// Saves [account] in the open vault, then closes the current screen.
/// Returns false when saving failed.
Future<bool> addAccountAndClose(BuildContext context, Account account) async {
  final saved = await runAction(
    context,
    () => AppScope.appOf(context).addAccount(account),
    failed: 'Could not save account',
  );
  if (!saved || !context.mounted) return saved;
  if (ModalRoute.of(context)?.isCurrent == true) {
    showAppToast(context, '${account.issuer} added');
    Navigator.pop(context);
  }
  return true;
}

/// A rounded brand tile: the issuer's color with a monogram glyph.
class BrandTile extends StatelessWidget {
  final Account account;
  final double size;
  final double radius;

  const BrandTile({
    super.key,
    required this.account,
    this.size = 44,
    this.radius = 13,
  });

  @override
  Widget build(BuildContext context) => MonogramTile(
    text: account.issuer,
    color: account.color,
    size: size,
    radius: radius,
  );
}

/// The issuer and account label displayed together on account surfaces.
class AccountCaption extends StatelessWidget {
  final Account account;
  final bool centered;
  final double titleSize;
  final double labelSize;
  final FontWeight titleWeight;

  const AccountCaption({
    super.key,
    required this.account,
    this.centered = false,
    this.titleSize = 16,
    this.labelSize = 13,
    this.titleWeight = FontWeight.w600,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: centered
          ? CrossAxisAlignment.center
          : CrossAxisAlignment.start,
      children: [
        Text(
          account.issuer,
          style: theme.ui(size: titleSize, weight: titleWeight),
        ),
        if (centered) const SizedBox(height: 2),
        Text(
          account.label,
          style: theme.ui(
            size: labelSize,
            weight: FontWeight.w400,
            color: theme.muted,
          ),
        ),
      ],
    );
  }
}

/// A progress ring encircling a circular brand tile (card "logo" mode).
class AccountTile extends StatelessWidget {
  final Account account;
  final double size;

  const AccountTile({super.key, required this.account, this.size = 42});

  @override
  Widget build(BuildContext context) => CountdownRing(
    period: account.period,
    size: size + 13,
    stroke: 3,
    child: BrandTile(account: account, size: size, radius: size / 2),
  );
}

/// Rebuilds every tick with the seconds left in the current [period], the
/// fraction of it left, and the color for that state.
Widget _countdown(
  int period,
  Widget Function(AppTheme theme, int remaining, double left, Color color)
  builder,
) => ValueListenableBuilder<int>(
  valueListenable: appTick,
  builder: (context, _, _) {
    final theme = context.theme;
    final remaining = Totp.remaining(period);
    final left = Totp.progress(period).clamp(0.0, 1.0);
    final color = remaining <= 5 ? AppTheme.danger : theme.accent;
    return builder(theme, remaining, left, color);
  },
);

/// A ring with the remaining seconds centered inside.
class CountdownRing extends StatelessWidget {
  final int period;
  final double size;
  final double stroke;
  final Widget? child;

  const CountdownRing({
    super.key,
    this.period = 30,
    this.size = 40,
    this.stroke = 3.5,
    this.child,
  });

  @override
  Widget build(BuildContext context) => _countdown(
    period,
    (theme, remaining, left, color) => SizedBox.square(
      dimension: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(
            size: Size.square(size),
            painter: _RingPainter(
              progress: left,
              stroke: stroke,
              track: theme.border,
              color: color,
            ),
          ),
          child ??
              Text(
                '$remaining',
                style: theme.mono(
                  size: size * 0.3,
                  color: remaining <= 5 ? color : theme.muted,
                ),
              ),
        ],
      ),
    ),
  );
}

/// Paints a circular progress ring (drains clockwise from 12 o'clock).
class _RingPainter extends CustomPainter {
  final double progress; // 1 -> 0
  final double stroke;
  final Color track;
  final Color color;

  _RingPainter({
    required this.progress,
    required this.stroke,
    required this.track,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final r = (size.shortestSide - stroke) / 2;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..color = track;
    canvas.drawCircle(center, r, paint);
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: r),
      -math.pi / 2,
      2 * math.pi * progress,
      false,
      paint
        ..strokeCap = StrokeCap.round
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(_RingPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.color != color ||
      oldDelegate.track != track;
}

/// A subtle draining line on the card's bottom edge (card "border" mode).
class PerimeterCountdown extends StatelessWidget {
  final int period;
  final double radius;

  const PerimeterCountdown({super.key, this.period = 30, this.radius = 22});

  @override
  Widget build(BuildContext context) {
    final inset = math.min(radius, 18.0) + 2;
    return _countdown(
      period,
      (theme, remaining, left, color) => Positioned(
        left: inset,
        right: inset,
        bottom: 5,
        height: 2.5,
        child: Center(
          child: FractionallySizedBox(
            widthFactor: left,
            child: Container(
              height: 2.5,
              decoration: BoxDecoration(
                color: color.withValues(alpha: remaining <= 5 ? 0.95 : 0.6),
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A small progress bar + remaining seconds (card "bar" mode).
class CountdownBar extends StatelessWidget {
  final int period;

  const CountdownBar({super.key, this.period = 30});

  @override
  Widget build(BuildContext context) => _countdown(
    period,
    (theme, remaining, left, color) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 36,
          height: 5,
          decoration: BoxDecoration(
            color: theme.border,
            borderRadius: BorderRadius.circular(4),
          ),
          clipBehavior: Clip.antiAlias,
          child: Align(
            alignment: Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: left,
              child: Container(
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: 16,
          child: Text(
            '$remaining',
            style: theme.mono(
              size: 12,
              weight: FontWeight.w500,
              color: remaining <= 5 ? color : theme.muted,
            ),
          ),
        ),
      ],
    ),
  );
}
