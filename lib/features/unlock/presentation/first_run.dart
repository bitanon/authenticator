import 'package:material_ui/material_ui.dart';

import '../../../app/app_actions.dart';
import '../../../app/app_scope.dart';
import '../../../shared/app_icons.dart';
import '../../../shared/layout.dart';
import '../../../shared/theme/app_theme.dart';
import '../../../shared/theme/tokens.dart';
import '../../../shared/widgets/basics.dart';
import '../../../shared/widgets/brand_mark.dart';
import '../../../shared/widgets/vault_seal.dart';
import '../../backup/presentation/restore/restore_wizard.dart';
import '../../settings/presentation/settings_screen.dart';

const _title = 'Create your first vault';
const _subtitle =
    'Your accounts stay encrypted on this device, behind a passphrase only '
    'you know.';

/// The first-run page around the Create vault [form]: one column on phones,
/// and on wide windows an introduction beside the form in a card.
class FirstRun extends StatelessWidget {
  const FirstRun({super.key, required this.form});

  final Widget form;

  @override
  Widget build(BuildContext context) {
    if (context.windowSize == WindowSize.expanded) return _Wide(form: form);
    final theme = context.theme;
    return ListView(
      children: [
        ResponsiveBody(
          maxWidth: 480,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: Space.lg),
              const _Brand(),
              const SizedBox(height: Space.xl),
              Center(child: VaultSeal(color: theme.ring, size: 112)),
              const SizedBox(height: Space.xl),
              const _Heading(center: true),
              const SizedBox(height: Space.xl),
              form,
              const SizedBox(height: Space.lg),
              const _RestoreLink(),
              const SizedBox(height: Space.xl),
            ],
          ),
        ),
      ],
    );
  }
}

/// Wide windows: the introduction and its facts on the left, the form in a
/// card on the right.
class _Wide extends StatelessWidget {
  const _Wide({required this.form});

  final Widget form;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final material = Theme.of(context);
    final card = Panel(
      padding: const EdgeInsets.all(Space.xl),
      child: Theme(
        // Fields stand out from the card they sit on.
        data: material.copyWith(
          inputDecorationTheme: material.inputDecorationTheme.copyWith(
            fillColor: theme.surface2,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: Space.lg,
          children: [
            Text('New vault', style: theme.headline),
            form,
          ],
        ),
      ),
    );
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        padding: const EdgeInsets.symmetric(
          horizontal: Space.xxl * 2,
          vertical: Space.xl,
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: constraints.maxHeight - Space.xl * 2,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const _Brand(),
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1120),
                  child: Row(
                    spacing: Space.xxl * 2,
                    children: [
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 480),
                            child: const _Introduction(),
                          ),
                        ),
                      ),
                      SizedBox(
                        width: 460,
                        child: Column(
                          spacing: Space.lg,
                          children: [card, const _RestoreLink()],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: Space.xl),
            ],
          ),
        ),
      ),
    );
  }
}

class _Introduction extends StatelessWidget {
  const _Introduction();

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        VaultSeal(color: theme.ring, size: 128),
        const SizedBox(height: Space.xl),
        const _Heading(center: false),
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
          text: 'Save an encrypted file, then restore it on any device.',
        ),
      ],
    );
  }
}

/// The brand, and Settings: with no vaults in use, this page is the only
/// way to the theme, restoring and Archived vaults.
class _Brand extends StatelessWidget {
  const _Brand();

  @override
  Widget build(BuildContext context) => Row(
    spacing: Space.sm,
    children: [
      const BrandMark(),
      Expanded(child: Text('Bitanon', style: context.theme.title)),
      IconSquareButton.action(
        AppActions.settings,
        onPressed: () => AppScope.shellOf(context).open(settingsPage),
      ),
    ],
  );
}

class _Heading extends StatelessWidget {
  const _Heading({required this.center});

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

/// "Have a backup file?" and the way to restore one instead.
class _RestoreLink extends StatelessWidget {
  const _RestoreLink();

  @override
  Widget build(BuildContext context) => Wrap(
    alignment: WrapAlignment.center,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      Text('Have a backup file?', style: context.theme.secondary),
      TextButton.icon(
        icon: Icon(AppActions.restoreBackup.icon.data),
        label: Text(AppActions.restoreBackup.label),
        onPressed: () => AppScope.shellOf(context).open(restorePage),
      ),
    ],
  );
}
