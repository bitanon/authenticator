import 'package:material_ui/material_ui.dart';

import '../../logic/import/qr_content.dart';
import '../../logic/state/app_pages.dart';
import '../../logic/state/app_scope.dart';
import '../../models/app_error.dart';
import '../../services/picked_file.dart';
import '../../services/qr_image.dart';
import '../overlays.dart';

/// Lets the user choose an image with a QR code, such as a screenshot of a
/// website's setup page, and opens the review list with its accounts. Needs
/// [readsQrImages]; the camera isn't used.
Future<void> importQrImage(BuildContext context) async {
  final shell = AppScope.shellOf(context);
  final session = AppScope.appOf(context).session;
  final autoLock = session.autoLock;
  final epoch = session.epoch;
  await runAction(context, () async {
    final path = await autoLock.whileAway(
      () => pickImagePath(title: 'Choose an image with a QR code'),
    );
    if (path == null) return;
    try {
      final content = firstQrContent(await readQrCodes(path));
      if (content == null) throw AppError.noQrCode;
      // A lock meanwhile ends the import: its accounts must not show over it.
      if (session.epoch != epoch) return;
      shell.open(
        AppPage.review(
          content.accounts,
          source: 'From a QR code',
          skipped: content.skipped,
          notice: content.total > 1
              ? 'This is part ${content.part + 1} of ${content.total}. Add '
                    'the other parts after adding these.'
              : null,
        ),
      );
    } finally {
      await clearPickedCopies();
    }
  });
}
