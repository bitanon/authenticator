import 'package:material_ui/material_ui.dart';
import 'package:qr/qr.dart';

class SetupQr extends StatelessWidget {
  final Uri uri;
  const SetupQr({super.key, required this.uri});

  @override
  Widget build(BuildContext context) {
    final code = QrCode(payload: QrPayload.fromString(uri.toString()));
    return CustomPaint(
      size: const Size.square(196),
      painter: _Modules(QrImage(code)),
    );
  }
}

class _Modules extends CustomPainter {
  final QrImage image;
  const _Modules(this.image);

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / (image.moduleCount + 8);
    final ink = Paint()
      ..color = Colors.black
      ..isAntiAlias = false;
    for (var row = 0; row < image.moduleCount; row++) {
      for (var col = 0; col < image.moduleCount; col++) {
        if (image.isDark(row, col)) {
          canvas.drawRect(
            Rect.fromLTWH((col + 4) * cell, (row + 4) * cell, cell, cell),
            ink,
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(_Modules oldDelegate) => oldDelegate.image != image;
}
