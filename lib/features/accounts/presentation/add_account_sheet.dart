import 'package:material_ui/material_ui.dart';

import '../../../app/app_actions.dart';
import '../../../app/app_scope.dart';
import '../../../shared/actions.dart';
import '../../../shared/overlays.dart';
import '../../../shared/widgets/basics.dart';
import 'file_import.dart';
import 'manual_add_screen.dart';
import 'scan_screen.dart';
import 'scanner_view.dart';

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
      run: (context) => AppScope.shellOf(context).open(scanPage),
    ),
  (
    action: AppActions.manual,
    detail: 'Type the key a website shows instead of a QR code',
    run: (context) => AppScope.shellOf(context).open(manualAddPage),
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
