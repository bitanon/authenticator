import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart' show appBuildName;
import 'package:material_ui/material_ui.dart';

import '../../services/open_link.dart';
import '../../shared/app_icons.dart';
import '../../shared/overlays.dart';
import '../../shared/theme/app_theme.dart';
import '../../shared/theme/tokens.dart';
import '../../shared/widgets/basics.dart';
import '../../shared/widgets/vault_seal.dart';

const _repository = 'https://github.com/bitanon/authenticator';
const _privacy = 'https://bitanon.dev/authenticator/privacy';

/// The line under the app's name: its [version], from the build, and who
/// made it. A build without a version leaves it out.
String madeByLine(String? version) =>
    version == null ? 'Made by Bitanon' : 'Version $version, made by Bitanon';

/// What the app is and what protects its data, with links to its source,
/// its issues, its maker and the libraries behind the encryption and codes.
class AboutSection extends StatelessWidget {
  const AboutSection({super.key});

  @override
  Widget build(BuildContext context) => const Panel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.lg,
      children: [
        _Heading(),
        Divider(height: 1),
        _Fact(
          AppIcon.offline,
          'Works offline',
          kIsWeb
              ? 'No account, no ads, no tracking. The only request is a '
                    'clock check with the server this page came from.'
              : 'No account, no ads, no tracking. The only request is a '
                    'clock check with cloudflare.com when the app starts, '
                    'then at most once an hour. Android 13 and later skip it '
                    'when the system has network time.',
        ),
        _Fact(
          AppIcon.encryption,
          'Argon2id and AES-256-GCM',
          'Every vault is sealed under your passphrase, with cipherlib.',
        ),
        _Fact(
          AppIcon.codes,
          'Standard codes',
          'TOTP, HOTP and Steam codes, made with hashlib.',
        ),
        Wrap(
          spacing: Space.sm,
          runSpacing: Space.sm,
          children: [
            _Link(AppIcon.sourceCode, 'Source code', _repository),
            _Link(
              AppIcon.reportProblem,
              'Report a problem',
              '$_repository/issues',
            ),
            _Link(AppIcon.website, 'bitanon.dev', 'https://bitanon.dev/'),
            _Link(
              AppIcon.encryption,
              'cipherlib',
              'https://bitanon.dev/cipherlib/',
            ),
            _Link(AppIcon.codes, 'hashlib', 'https://bitanon.dev/hashlib/'),
            _Link(AppIcon.privacy, 'Privacy', _privacy),
            _Licenses(),
          ],
        ),
      ],
    ),
  );
}

/// The seal, the app's name, its version and its maker.
class _Heading extends StatelessWidget {
  const _Heading();

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    return Row(
      spacing: Space.md,
      children: [
        VaultSeal(color: theme.accent, size: 56),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                container: true,
                header: true,
                child: Text('Bitanon Authenticator', style: theme.headline),
              ),
              Text(madeByLine(appBuildName), style: theme.caption),
            ],
          ),
        ),
      ],
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact(this.icon, this.title, this.text);

  final AppIcon icon;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    return MergeSemantics(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: Space.md,
        children: [
          Icon(icon.data, size: IconSizes.md * 0.9, color: theme.accentText),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: Space.xs * 0.5,
              children: [
                Text(title, style: theme.label),
                Text(text, style: theme.secondary),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A small button that opens [url] in the browser.
class _Link extends StatelessWidget {
  const _Link(this.icon, this.label, this.url);

  final AppIcon icon;
  final String label;
  final String url;

  @override
  Widget build(BuildContext context) => Semantics(
    link: true,
    child: _Chip(icon, label, () => _open(context)),
  );

  Future<void> _open(BuildContext context) async {
    if (await openLink(Uri.parse(url))) return;
    if (context.mounted) showSnack(context, "Couldn't open $label.");
  }
}

/// The licenses of the app's fonts and of the packages it is built from.
class _Licenses extends StatelessWidget {
  const _Licenses();

  @override
  Widget build(BuildContext context) => _Chip(
    AppIcon.licenses,
    'Licenses',
    () => showLicensePage(
      context: context,
      applicationName: 'Bitanon Authenticator',
      applicationVersion: appBuildName,
    ),
  );
}

/// A small rounded button in the row of links.
class _Chip extends StatelessWidget {
  const _Chip(this.icon, this.label, this.onPressed);

  final AppIcon icon;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
    style: OutlinedButton.styleFrom(
      visualDensity: VisualDensity.compact,
      shape: const StadiumBorder(),
      padding: const EdgeInsets.symmetric(horizontal: Space.sm * 1.25),
      textStyle: context.theme.label,
    ),
    icon: Icon(icon.data, size: IconSizes.sm * 0.9),
    label: Text(label),
    onPressed: onPressed,
  );
}
