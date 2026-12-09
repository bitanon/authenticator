import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../shared/theme.dart';

/// A live QR scanner (mobile_scanner) wrapped in the design's square viewfinder
/// with accent corner brackets and an animated scan line.
class ScannerView extends StatefulWidget {
  /// Returns true when the caller can use the code and scanning can stop.
  final bool Function(String rawValue) onCode;

  const ScannerView({super.key, required this.onCode});

  @override
  State<ScannerView> createState() => _ScannerViewState();
}

class _ScannerViewState extends State<ScannerView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _scan = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  )..repeat(reverse: true);
  bool _handled = false;

  @override
  void dispose() {
    _scan.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    if (_handled) return;
    for (final b in capture.barcodes) {
      final v = b.rawValue;
      if (v != null && v.isNotEmpty && widget.onCode(v)) {
        _handled = true;
        break;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final side = BorderSide(color: theme.accent, width: 3);
    const corner = Radius.circular(16);
    Widget bracket(bool top, bool left) => Positioned(
      top: top ? -2 : null,
      bottom: top ? null : -2,
      left: left ? -2 : null,
      right: left ? null : -2,
      child: Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          border: Border(
            top: top ? side : BorderSide.none,
            bottom: top ? BorderSide.none : side,
            left: left ? side : BorderSide.none,
            right: left ? BorderSide.none : side,
          ),
          borderRadius: BorderRadius.only(
            topLeft: top && left ? corner : Radius.zero,
            topRight: top && !left ? corner : Radius.zero,
            bottomLeft: !top && left ? corner : Radius.zero,
            bottomRight: !top && !left ? corner : Radius.zero,
          ),
        ),
      ),
    );

    return AspectRatio(
      aspectRatio: 1,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppTheme.radius),
        child: Stack(
          fit: StackFit.expand,
          children: [
            MobileScanner(
              fit: BoxFit.cover,
              onDetect: _onDetect,
              errorBuilder: (_, _) => Container(
                color: const Color(0xFF0C0E13),
                alignment: Alignment.center,
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 12,
                  children: [
                    Icon(Icons.qr_code_2, size: 40, color: theme.dim),
                    Text(
                      'Camera unavailable on this device.\n'
                      'Use "Enter manually" instead.',
                      textAlign: TextAlign.center,
                      style: theme.ui(
                        size: 13.5,
                        weight: FontWeight.w400,
                        color: theme.muted,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Container(color: Colors.black.withValues(alpha: 0.30)),
            LayoutBuilder(
              builder: (context, c) {
                final frame = c.maxWidth * 0.64;
                return Center(
                  child: SizedBox.square(
                    dimension: frame,
                    child: Stack(
                      children: [
                        bracket(true, true),
                        bracket(true, false),
                        bracket(false, true),
                        bracket(false, false),
                        AnimatedBuilder(
                          animation: _scan,
                          builder: (context, _) => Positioned(
                            left: 6,
                            right: 6,
                            top:
                                Curves.easeInOut.transform(_scan.value) *
                                (frame - 4),
                            child: Container(
                              height: 2.5,
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [
                                    Colors.transparent,
                                    theme.accent,
                                    Colors.transparent,
                                  ],
                                ),
                                borderRadius: BorderRadius.circular(2),
                                boxShadow: [
                                  BoxShadow(
                                    color: theme.accent,
                                    blurRadius: 14,
                                    spreadRadius: 2,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
