import 'package:material_ui/material_ui.dart';

import '../../logic/import/qr_content.dart';
import '../../logic/state/app_pages.dart';
import '../../logic/state/app_scope.dart';
import '../../services/picked_file.dart';
import '../../services/qr_image.dart';
import '../../shared/app_icons.dart';
import '../../shared/forms.dart';
import '../../shared/layout.dart';
import '../../shared/theme/app_theme.dart';
import '../../shared/theme/tokens.dart';
import '../../shared/widgets/pages.dart';
import 'scanner_view.dart';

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
    final content = readQrContent(raw);
    if (content == null) {
      setState(
        () => _notice = 'This QR code holds no account Bitanon can add.',
      );
      return false;
    }
    AppScope.shellOf(context).replace<ScanPage>(
      AppPage.review(
        content.accounts,
        source: 'From a QR code',
        skipped: content.skipped,
        notice: content.total > 1
            ? 'This is part ${content.part + 1} of ${content.total}. Scan '
                  'the other parts after adding these.'
            : null,
      ),
    );
    return true;
  }

  Future<void> _chooseImage() async {
    final autoLock = AppScope.appOf(context).session.autoLock;
    final path = await autoLock.whileAway(
      () => pickImagePath(title: 'Choose an image with a QR code'),
    );
    if (path == null) return;
    try {
      final values = await readQrCodes(path);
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
