import 'package:material_ui/material_ui.dart';

import '../../services/qr_image.dart';
import '../../shared/app_icons.dart';
import '../../shared/prompts/add_account_sheet.dart';
import '../../shared/theme/app_theme.dart';
import '../../shared/theme/tokens.dart';
import '../../shared/widgets/basics.dart';

/// A vault with no accounts yet: the ways to add one, large.
class EmptyVault extends StatelessWidget {
  const EmptyVault({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(Space.xl),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Space.md,
            children: [
              const Center(child: IconWell(icon: AppIcon.add, size: 64)),
              Text(
                'Add your first account',
                style: theme.headline,
                textAlign: TextAlign.center,
              ),
              Text(
                canScanQr
                    ? 'Scan the QR code a website shows when you turn on '
                          'two-step sign-in, paste its setup link, type its '
                          'setup key, or import a file from another app.'
                    : 'Paste the setup link or type the setup key a website '
                          'shows when you turn on two-step sign-in, or import '
                          'a file from another app.',
                style: theme.body,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: Space.sm),
              for (final (i, way) in addAccountWays.indexed)
                if (i == 0)
                  FilledButton.icon(
                    icon: Icon(way.action.icon.data),
                    label: Text(way.action.label),
                    onPressed: () => way.run(context),
                  )
                else
                  OutlinedButton.icon(
                    icon: Icon(way.action.icon.data),
                    label: Text(way.action.label),
                    onPressed: () => way.run(context),
                  ),
            ],
          ),
        ),
      ),
    );
  }
}
