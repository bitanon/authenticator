import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../shared/app_icons.dart';
import '../../../shared/overlays.dart';
import '../domain/app_settings.dart';
import 'settings_screen.dart';

/// The version, the libraries behind the encryption and codes, and the
/// licenses.
class AboutSection extends StatelessWidget {
  const AboutSection({super.key});

  @override
  Widget build(BuildContext context) {
    ListTile link(AppIcon icon, String title, String name, String url) =>
        ListTile(
          leading: Icon(icon.data),
          title: Text(title),
          subtitle: Text(name),
          trailing: Icon(AppIcon.link.data),
          onTap: () => _open(context, name, url),
        );
    return SettingsCard(
      children: [
        ListTile(
          leading: Icon(AppIcon.info.data),
          title: const Text('Version'),
          trailing: const Text(appVersion),
        ),
        link(
          AppIcon.lock,
          'Encryption',
          'cipherlib',
          'https://bitanon.dev/cipherlib/',
        ),
        link(AppIcon.timer, 'Codes', 'hashlib', 'https://bitanon.dev/hashlib/'),
        link(AppIcon.brand, 'Made by', 'Bitanon', 'https://bitanon.dev/'),
        ListTile(
          leading: Icon(AppIcon.info.data),
          title: const Text('Licenses'),
          trailing: Icon(AppIcon.forward.data),
          onTap: () => showLicensePage(
            context: context,
            applicationName: 'Bitanon Authenticator',
            applicationVersion: appVersion,
          ),
        ),
      ],
    );
  }

  static Future<void> _open(
    BuildContext context,
    String name,
    String url,
  ) async {
    try {
      final opened = await launchUrl(
        Uri.parse(url),
        mode: LaunchMode.externalApplication,
      );
      if (opened) return;
    } catch (_) {
      // Launchers may throw when the platform has no handler.
    }
    if (context.mounted) showSnack(context, "Couldn't open $name.");
  }
}
