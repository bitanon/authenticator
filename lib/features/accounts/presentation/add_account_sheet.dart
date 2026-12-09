import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/app.dart';
import '../../../shared/overlays.dart';
import '../../../shared/theme.dart';
import '../../../shared/widgets.dart';
import 'import_screen.dart';
import 'manual_add_screen.dart';
import 'scan_screen.dart';

/// Offers the ways to add an account: scan, type or import.
void openAddAccountSheet(BuildContext context) {
  final hasScanner =
      kIsWeb ||
      switch (defaultTargetPlatform) {
        TargetPlatform.android ||
        TargetPlatform.iOS ||
        TargetPlatform.macOS => true,
        _ => false,
      };
  showAppSheet(
    context: context,
    title: 'Add account',
    builder: (ctx) {
      final theme = ctx.theme;
      Widget option(IconData icon, String title, String subtitle, Widget to) =>
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: ListTile(
              onTap: () {
                Navigator.pop(ctx);
                Navigator.push(context, appRoute(to));
              },
              tileColor: theme.surface2,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: theme.border),
              ),
              leading: IconWell(icon: icon),
              title: Text(title, style: theme.title),
              subtitle: Text(subtitle, style: theme.secondary),
              trailing: Icon(Icons.chevron_right, size: 20, color: theme.muted),
            ),
          );
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (hasScanner)
            option(
              Icons.qr_code_2,
              'Scan QR code',
              'Point your camera at a setup code',
              const ScanScreen(),
            ),
          option(
            Icons.edit,
            'Enter manually',
            'Type a setup key or otpauth URL',
            const ManualAddScreen(),
          ),
          if (hasScanner)
            option(
              Icons.download,
              'Import from Google Authenticator',
              'Batch-transfer your existing accounts',
              const ImportScreen(),
            ),
        ],
      );
    },
  );
}
