import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../app/app_scope.dart';
import '../../../app/shell/shell_state.dart';
import '../../../shared/app_icons.dart';
import '../../../shared/forms.dart';
import '../../../shared/layout.dart';
import '../../../shared/theme/app_theme.dart';
import '../../../shared/theme/tokens.dart';
import '../../../shared/widgets/pages.dart';
import '../../../vault/model/account.dart';
import '../domain/ga_migration.dart';
import '../domain/otpauth.dart';
import 'file_import.dart';
import 'review_list.dart';
import 'scanner_view.dart';

const scanPage = ShellPage('scan', _build, ofVault: true);

Widget _build(BuildContext context) => const ScanScreen();

/// Scans a setup QR code or a Google Authenticator export, from the camera
/// or an image, then opens the review list.
class ScanScreen extends StatefulWidget {
  const ScanScreen({super.key});

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> {
  String? _notice;

  /// Opens the review list for [raw], or explains why it can't.
  bool _use(String raw) {
    final part = GoogleAuthMigration.parsePart(raw);
    final List<Account> found = [
      ...?part?.accounts,
      if (part == null) ?OtpAuth.parse(raw),
    ];
    if (found.isEmpty) {
      setState(
        () => _notice = 'This QR code holds no account Bitanon can add.',
      );
      return false;
    }
    final total = part?.total ?? 1;
    AppScope.shellOf(context).replace(
      'scan',
      reviewPage(
        found,
        source: 'From a QR code',
        skipped: part?.skipped ?? 0,
        notice: total > 1
            ? 'This is part ${part!.index + 1} of $total. Scan the other '
                  'parts after adding these.'
            : null,
      ),
    );
    return true;
  }

  Future<void> _chooseImage() async {
    final autoLock = AppScope.appOf(context).session.autoLock;
    final file = await autoLock.whileAway(
      () => FilePicker.pickFile(
        dialogTitle: 'Choose an image with a QR code',
        type: FileType.image,
      ),
    );
    final path = file?.path;
    if (path == null) return;
    try {
      final capture = await MobileScannerPlatform.instance.analyzeImage(
        path,
        formats: const [BarcodeFormat.qrCode],
      );
      final values = [
        for (final barcode in capture?.barcodes ?? const <Barcode>[])
          ?barcode.rawValue,
      ];
      if (!mounted) return;
      if (!values.any(_use)) {
        setState(() => _notice = 'No QR code Bitanon can use was found.');
      }
    } finally {
      await clearPickedCopies();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    return BackPage(
      title: 'Scan a QR code',
      subtitle: 'A setup QR code or a Google Authenticator export',
      child: ListView(
        children: [
          ResponsiveBody(
            maxWidth: 440,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: Space.md,
              children: [
                ScannerView(onCode: _use),
                if (_notice case final notice?)
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      notice,
                      style: theme.secondary.copyWith(color: theme.danger),
                    ),
                  ),
                Text(
                  'To move accounts from Google Authenticator, open its menu, '
                  'choose Transfer accounts, then Export, and scan each code '
                  'it shows.',
                  style: theme.secondary,
                ),
                if (readsQrImages)
                  BusyButton(
                    label: 'Choose an image',
                    icon: AppIcon.image,
                    outlined: true,
                    onPressed: _chooseImage,
                  ),
                const SizedBox(height: Space.xl),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
