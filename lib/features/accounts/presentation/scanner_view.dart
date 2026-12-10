import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../shared/app_icons.dart';
import '../../../shared/theme/app_theme.dart';
import '../../../shared/theme/tokens.dart';

/// Reading QR codes from images needs the platform's barcode reader.
bool get readsQrImages =>
    !kIsWeb &&
    switch (defaultTargetPlatform) {
      TargetPlatform.android ||
      TargetPlatform.iOS ||
      TargetPlatform.macOS => true,
      _ => false,
    };

/// Whether QR codes can be scanned here at all: from the camera on the web,
/// and from the camera or an image on Android, iOS and macOS. Windows and
/// Linux have neither.
bool get canScanQr => kIsWeb || readsQrImages;

/// A live QR scanner in a square viewfinder, with corner brackets and a
/// scan line that stays still when the system asks for reduced motion.
class ScannerView extends StatefulWidget {
  const ScannerView({super.key, required this.onCode});

  /// Returns true when the caller can use the code and scanning can stop.
  final bool Function(String rawValue) onCode;

  @override
  State<ScannerView> createState() => _ScannerViewState();
}

class _ScannerViewState extends State<ScannerView>
    with SingleTickerProviderStateMixin {
  late final _line = AnimationController(
    vsync: this,
    duration: Motion.slow * 4,
  );
  var _handled = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _line.value = 0.5;
    } else if (!_line.isAnimating) {
      _line.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _line.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    if (_handled) return;
    for (final barcode in capture.barcodes) {
      final value = barcode.rawValue;
      if (value != null && value.isNotEmpty && widget.onCode(value)) {
        _handled = true;
        return;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    return AspectRatio(
      aspectRatio: 1,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(Radii.lg),
        child: Stack(
          fit: StackFit.expand,
          children: [
            MobileScanner(
              fit: BoxFit.cover,
              onDetect: _onDetect,
              errorBuilder: (context, _) => ColoredBox(
                color: theme.surface2,
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(Space.xl),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      spacing: Space.md,
                      children: [
                        Icon(AppIcon.scan.data, size: 40, color: theme.dim),
                        Text(
                          readsQrImages
                              ? "The camera isn't available. Choose an image, "
                                    'or enter the setup key instead.'
                              : "The camera isn't available. Enter the setup "
                                    'key instead.',
                          textAlign: TextAlign.center,
                          style: theme.secondary,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const ColoredBox(color: FixedColors.scrim),
            LayoutBuilder(
              builder: (context, box) => Center(
                child: SizedBox.square(
                  dimension: box.maxWidth * 0.64,
                  child: AnimatedBuilder(
                    animation: _line,
                    builder: (context, _) => CustomPaint(
                      painter: _Viewfinder(theme.ring, _line.value),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Corner brackets and the scan line at [line], from 0 at the top to 1.
class _Viewfinder extends CustomPainter {
  _Viewfinder(this.color, this.line);

  final Color color;
  final double line;

  @override
  void paint(Canvas canvas, Size size) {
    const arm = 34.0;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    final w = size.width;
    final h = size.height;
    for (final (x, y, dx, dy) in [
      (0.0, 0.0, 1.0, 1.0),
      (w, 0.0, -1.0, 1.0),
      (0.0, h, 1.0, -1.0),
      (w, h, -1.0, -1.0),
    ]) {
      canvas.drawPath(
        Path()
          ..moveTo(x, y + dy * arm)
          ..lineTo(x, y)
          ..lineTo(x + dx * arm, y),
        paint,
      );
    }
    final y = Curves.easeInOut.transform(line) * (h - 4) + 2;
    final rect = Rect.fromLTWH(6, y - 1, w - 12, 2.5);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          colors: [
            color.withValues(alpha: 0),
            color,
            color.withValues(alpha: 0),
          ],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(_Viewfinder old) => old.line != line || old.color != color;
}
