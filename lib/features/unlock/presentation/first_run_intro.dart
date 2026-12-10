import 'package:material_ui/material_ui.dart';

import '../../../shared/app_icons.dart';
import '../../../shared/theme/app_theme.dart';
import '../../../shared/theme/tokens.dart';
import '../../../shared/widgets/basics.dart';
import '../../../shared/widgets/vault_seal.dart';

const _title = 'Choose your passphrase';
const _subtitle =
    'One passphrase opens all your vaults. Your accounts stay encrypted on '
    'this device behind it.';

/// The wide layout's introduction: the seal, the heading and three facts
/// about how the app keeps accounts safe.
class FirstRunIntroduction extends StatelessWidget {
  const FirstRunIntroduction({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        VaultSeal(color: theme.ring, size: 128),
        const SizedBox(height: Space.xl),
        const FirstRunHeading(center: false),
        const SizedBox(height: Space.xl),
        const _Fact(
          icon: AppIcon.lock,
          title: 'Encrypted on this device',
          text:
              'AES-256 under a key made from your passphrase. Accounts '
              'stay here unless you save a backup.',
        ),
        const _Fact(
          icon: AppIcon.passphrase,
          title: 'Only you know the passphrase',
          text: "Bitanon never stores it and can't recover it.",
        ),
        const _Fact(
          icon: AppIcon.backup,
          title: 'Backups you control',
          text:
              'Save every vault in one encrypted file, and restore it on '
              'any device with your passphrase.',
        ),
      ],
    );
  }
}

/// The first-run title and the line under it.
class FirstRunHeading extends StatelessWidget {
  const FirstRunHeading({required this.center, super.key});

  final bool center;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final align = center ? TextAlign.center : TextAlign.start;
    return Column(
      crossAxisAlignment: center
          ? CrossAxisAlignment.center
          : CrossAxisAlignment.start,
      spacing: Space.md,
      children: [
        Semantics(
          container: true,
          header: true,
          child: Text(_title, style: theme.display, textAlign: align),
        ),
        Text(_subtitle, style: theme.body, textAlign: align),
      ],
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact({required this.icon, required this.title, required this.text});

  final AppIcon icon;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.lg),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: Space.lg,
        children: [
          IconWell(icon: icon),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: Space.xs,
              children: [
                Text(title, style: theme.title),
                Text(text, style: theme.secondary),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
