import 'package:material_ui/material_ui.dart';
import 'package:qr/qr.dart';

import '../../../shared/overlays.dart';
import '../../../shared/theme.dart';
import '../domain/account.dart';
import '../domain/otpauth.dart';
import 'account_widgets.dart';

/// Shows the account's setup QR code so another device can copy it.
void showAccountQrSheet(BuildContext context, Account account) {
  final qr = QrImage(
    QrCode(payload: QrPayload.fromString(OtpAuth.setupUri(account).toString())),
  );
  showAppSheet(
    context: context,
    title: 'Account QR code',
    builder: (ctx) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            boxShadow: const [
              BoxShadow(
                color: Color(0x4D000000),
                blurRadius: 30,
                offset: Offset(0, 8),
              ),
            ],
          ),
          child: CustomPaint(
            size: const Size.square(196),
            painter: _QrPainter(qr),
          ),
        ),
        const SizedBox(height: 18),
        AccountCaption(account: account, centered: true, labelSize: 13.5),
        const SizedBox(height: 16),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 280),
          child: Text(
            'Scan this on another device to copy the account. Keep it '
            'private - it contains your secret key.',
            textAlign: TextAlign.center,
            style: ctx.theme.caption.copyWith(height: 1.4),
          ),
        ),
      ],
    ),
  );
}

class _QrPainter extends CustomPainter {
  final QrImage image;
  const _QrPainter(this.image);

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
  bool shouldRepaint(_QrPainter oldDelegate) => oldDelegate.image != image;
}
