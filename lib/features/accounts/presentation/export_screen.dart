import 'package:material_ui/material_ui.dart';
import 'package:qr/qr.dart';

import '../../../app/shell/shell_state.dart';
import '../../../shared/app_icons.dart';
import '../../../shared/format.dart';
import '../../../shared/layout.dart';
import '../../../shared/theme/app_theme.dart';
import '../../../shared/theme/tokens.dart';
import '../../../shared/widgets/pages.dart';
import '../../../vault/model/account.dart';
import '../domain/ga_migration.dart';
import '../domain/otpauth.dart';

/// The export page for [accounts]. Open it only after access is confirmed.
ShellPage exportPage(List<Account> accounts) => ShellPage(
  'export',
  (_) => ExportScreen(accounts: accounts),
  ofVault: true,
);

/// Shows QR codes another app can scan: a setup code for one account, or
/// Google Authenticator transfer codes for several.
class ExportScreen extends StatefulWidget {
  const ExportScreen({super.key, required this.accounts});

  final List<Account> accounts;

  @override
  State<ExportScreen> createState() => _ExportScreenState();
}

class _ExportScreenState extends State<ExportScreen> {
  late final List<String> _codes;
  var _skipped = 0;
  var _page = 0;

  @override
  void initState() {
    super.initState();
    if (widget.accounts.length == 1) {
      _codes = [OtpAuth.setupUri(widget.accounts.single).toString()];
    } else {
      final encoded = GoogleAuthMigration.encode(widget.accounts);
      _codes = encoded.codes;
      _skipped = encoded.skipped.length;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final single = widget.accounts.length == 1;
    return BackPage(
      title: single
          ? 'Export ${widget.accounts.single.name}'
          : 'Export accounts',
      subtitle: single
          ? 'A setup QR code'
          : 'Transfer QR codes for Google Authenticator and others',
      child: ListView(
        children: [
          ResponsiveBody(
            maxWidth: 420,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: Space.lg,
              children: [
                Text(
                  'Scan this on another device to add '
                  '${single ? 'the account' : 'the accounts'}. Keep it '
                  'private: it holds the setup keys.',
                  style: theme.body,
                ),
                if (_codes.isNotEmpty) _QrCard(_codes[_page]),
                if (_codes.length > 1) _pager(theme),
                if (_skipped > 0)
                  Text(
                    "${countLabel(_skipped, 'account')} can't go in a "
                    'transfer QR code, such as Steam accounts or codes that '
                    "don't change every 30 seconds. Export them one at a "
                    'time from their details.',
                    style: theme.secondary,
                  ),
                const SizedBox(height: Space.xl),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _pager(AppTheme theme) => Row(
    children: [
      IconButton(
        tooltip: 'Previous QR code',
        icon: Icon(AppIcon.back.data),
        onPressed: _page == 0 ? null : () => setState(() => _page--),
      ),
      Expanded(
        child: Text(
          'QR code ${_page + 1} of ${_codes.length}',
          textAlign: TextAlign.center,
          style: theme.label,
        ),
      ),
      IconButton(
        tooltip: 'Next QR code',
        icon: Icon(AppIcon.forward.data),
        onPressed: _page == _codes.length - 1
            ? null
            : () => setState(() => _page++),
      ),
    ],
  );
}

class _QrCard extends StatelessWidget {
  const _QrCard(this.content);

  final String content;

  @override
  Widget build(BuildContext context) {
    final image = QrImage(QrCode(payload: QrPayload.fromString(content)));
    return Semantics(
      label: 'QR code',
      image: true,
      child: AspectRatio(
        aspectRatio: 1,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: FixedColors.qrPaper,
            borderRadius: BorderRadius.circular(Radii.md),
          ),
          child: CustomPaint(painter: _QrPainter(image)),
        ),
      ),
    );
  }
}

/// Black modules on white, with a four-module quiet zone.
class _QrPainter extends CustomPainter {
  const _QrPainter(this.image);

  final QrImage image;

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / (image.moduleCount + 8);
    final ink = Paint()
      ..color = FixedColors.qrInk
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
  bool shouldRepaint(_QrPainter old) => old.image != image;
}
