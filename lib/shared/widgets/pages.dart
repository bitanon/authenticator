import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app_icons.dart';
import '../layout.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import 'basics.dart';

/// A page on the app's ground: the glow and safe-area padding.
class AppScaffold extends StatelessWidget {
  const AppScaffold({
    super.key,
    required this.body,
    this.glow,
    this.besideRail = false,
    this.engraved = false,
    this.floatingActionButton,
    this.floatingActionButtonLocation,
  });

  final Widget body;

  /// The glow's color: the vault's on a vault's pages. Other pages glow in
  /// the accent, or not at all when [besideRail].
  final Color? glow;

  /// Whether the page sits beside the vault rail, which glows for it.
  final bool besideRail;

  /// Whether to engrave fine curves in the top right, as on first run.
  final bool engraved;

  /// A button over the page. Snackbars keep clear of it.
  final Widget? floatingActionButton;
  final FloatingActionButtonLocation? floatingActionButtonLocation;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    return AnnotatedRegion(
      value: theme.dark
          ? SystemUiOverlayStyle.light
          : SystemUiOverlayStyle.dark,
      child: Scaffold(
        floatingActionButton: floatingActionButton,
        floatingActionButtonLocation: floatingActionButtonLocation,
        body: Backdrop(
          glow: glow ?? (besideRail ? null : theme.accent),
          engraved: engraved,
          child: SafeArea(
            minimum: EdgeInsets.only(bottom: navigationInset(context)),
            child: body,
          ),
        ),
      ),
    );
  }
}

/// Paints the ground behind [child]: a glow from the top left, a cool
/// shade at the bottom right and, when [engraved], fine curves in the top
/// right.
class Backdrop extends StatelessWidget {
  const Backdrop({
    super.key,
    required this.glow,
    this.engraved = false,
    required this.child,
  });

  /// The glow's color, or null for none.
  final Color? glow;
  final bool engraved;
  final Widget child;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _BackdropPainter(context.theme, glow, engraved),
    child: child,
  );
}

class _BackdropPainter extends CustomPainter {
  _BackdropPainter(this.theme, this.glow, this.engraved);

  final AppTheme theme;
  final Color? glow;
  final bool engraved;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = theme.bg);
    if (glow case final color?) {
      _glow(canvas, Offset.zero, 520, theme.glow(color));
    }
    _glow(canvas, Offset(size.width, size.height), 460, [
      theme.glowCool,
      theme.glowCool.withValues(alpha: 0),
    ]);
    if (engraved) _engrave(canvas, size);
  }

  void _glow(Canvas canvas, Offset center, double radius, List<Color> colors) {
    final rect = Rect.fromCircle(center: center, radius: radius);
    canvas.drawRect(
      rect,
      Paint()..shader = RadialGradient(colors: colors).createShader(rect),
    );
  }

  /// Curves fanning across a 390 by 320 field, fading out from the corner.
  void _engrave(Canvas canvas, Size size) {
    const h = 320.0;
    final width = math.min(390.0, size.width) * 0.7;
    final field = Rect.fromLTWH(size.width - width - 40, 0, width + 40, h);
    canvas.saveLayer(field, Paint());
    final line = Paint()
      ..color = theme.etch
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8;
    final count = (width / 13).round();
    for (var i = 0; i < count; i++) {
      final x = size.width - width + i * 9;
      final path = Path()
        ..moveTo(x, h + 2)
        ..cubicTo(
          x + width * 0.6,
          h * 0.88,
          x + width * 0.28,
          h * 0.18,
          x + width,
          -2,
        );
      canvas.drawPath(path, line);
    }
    final fade = Rect.fromCircle(center: Offset(size.width, 0), radius: 400);
    canvas.drawRect(
      field,
      Paint()
        ..blendMode = BlendMode.dstIn
        ..shader = const RadialGradient(
          colors: FixedColors.fade,
          stops: [0, 0.475, 1],
        ).createShader(fade),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_BackdropPainter old) =>
      old.theme != theme || old.glow != glow || old.engraved != engraved;
}

/// A page or pane with a header: an optional back button, [title], an
/// optional [subtitle] and [actions], above a flexible [child].
class BackPage extends StatelessWidget {
  const BackPage({
    super.key,
    required this.title,
    this.subtitle,
    this.actions = const [],
    this.canGoBack = true,
    required this.child,
  });

  final String title;
  final String? subtitle;
  final List<Widget> actions;

  /// Whether to show the back button. Panes beside a list leave it out.
  final bool canGoBack;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            Space.lg,
            Space.sm,
            Space.lg,
            Space.md,
          ),
          child: Row(
            spacing: Space.md,
            children: [
              if (canGoBack)
                IconSquareButton(
                  icon: AppIcon.back,
                  tooltip: 'Back',
                  onPressed: () => Navigator.maybePop(context),
                ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      container: true,
                      header: true,
                      child: Text(title, style: theme.headline),
                    ),
                    if (subtitle case final subtitle?)
                      Text(subtitle, style: theme.caption),
                  ],
                ),
              ),
              ...actions,
            ],
          ),
        ),
        Expanded(child: child),
      ],
    );
  }
}
