import 'package:material_ui/material_ui.dart';

import '../../logic/state/app_pages.dart';
import '../../logic/state/app_scope.dart';
import '../../services/qr_image.dart';
import '../actions.dart';
import '../overlays.dart';
import '../widgets/basics.dart';
import 'import_file.dart';
import 'paste_link_prompt.dart';
import 'qr_image_import.dart';

typedef AddWay = ({
  AppAction action,
  String detail,
  void Function(BuildContext context) run,
});

/// The ways to add an account, in the order they are offered.
final List<AddWay> addAccountWays = [
  if (canScanQr)
    (
      action: AppActions.scan,
      detail: 'From a website, or a Google Authenticator export',
      run: (context) => AppScope.shellOf(context).open(const AppPage.scan()),
    ),
  if (readsQrImages)
    (
      action: AppActions.chooseQrImage,
      detail: 'A screenshot or photo of a setup QR code',
      run: importQrImage,
    ),
  (
    action: AppActions.pasteLink,
    detail: 'A link that starts with otpauth:// or otpauth-migration://',
    run: pasteSetupLinks,
  ),
  (
    action: AppActions.manual,
    detail: 'Type the key a website shows instead of a QR code',
    run: (context) =>
        AppScope.shellOf(context).open(const AppPage.enterSetupKey()),
  ),
  (
    action: AppActions.importFile,
    detail: 'Aegis, 2FAS, Bitwarden, andOTP, Ente Auth or a list of links',
    run: importAccountFile,
  ),
];

/// Asks how to add an account.
Future<void> openAddAccount(BuildContext context) => showAdaptive<void>(
  context,
  title: AppActions.addAccount.label,
  builder: (sheet) => Column(
    children: [
      for (final way in addAccountWays)
        ListTile(
          leading: IconWell(icon: way.action.icon),
          title: Text(way.action.label),
          subtitle: Text(way.detail),
          onTap: () {
            Navigator.pop(sheet);
            way.run(context);
          },
        ),
    ],
  ),
);
