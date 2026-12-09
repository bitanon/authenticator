import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../app/app.dart';
import '../../../shared/overlays.dart';
import '../../../shared/theme.dart';
import '../../../shared/util.dart';
import '../../../shared/widgets.dart';
import '../../backup/presentation/backup_actions.dart';
import '../../unlock/presentation/credential_prompt.dart';

/// App-wide settings, opened from the vault chooser. Appearance, all-vault
/// backup and about information live here; anything tied to a single vault is
/// in [VaultSettingsScreen] instead.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.appOf(context);
    Widget link(String label, String url) => TextButton(
      onPressed: () => _openLink(context, label, url),
      child: Text(label),
    );
    return BackPage(
      title: 'Settings',
      child: ListenableBuilder(
        listenable: app,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.fromLTRB(18, 6, 18, 40),
          children: [
            _appearanceGroup(context),
            _group(context, 'Backup', [
              _row(
                context,
                Icons.backup_outlined,
                'Back up or restore all vaults',
                onTap: () => showBackupActions(context),
              ),
            ]),
            _group(context, 'About', [
              _row(context, Icons.info_outline, 'Version', detail: '1.0.0'),
              _row(
                context,
                Icons.verified_user_outlined,
                'Encryption',
                trailing: link('cipherlib', 'https://bitanon.dev/cipherlib/'),
              ),
              _row(
                context,
                Icons.schedule,
                'Code engine',
                trailing: link('hashlib', 'https://bitanon.dev/hashlib/'),
              ),
              _row(
                context,
                Icons.code,
                'Developer',
                trailing: link('Bitanon', 'https://bitanon.dev/'),
              ),
            ]),
            _footer(context, countLabel(app.vaultCount, 'vault')),
          ],
        ),
      ),
    );
  }

  static Future<void> _openLink(
    BuildContext context,
    String label,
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
    if (context.mounted) showAppToast(context, 'Could not open $label');
  }
}

/// Security and backup settings reached from an open vault. The passphrase and
/// biometric enrollment belong to that vault. Auto-lock and code visibility
/// apply across vaults.
class VaultSettingsScreen extends StatefulWidget {
  const VaultSettingsScreen({super.key});

  @override
  State<VaultSettingsScreen> createState() => _VaultSettingsScreenState();
}

class _VaultSettingsScreenState extends State<VaultSettingsScreen> {
  bool _changingBiometrics = false;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.appOf(context);
    return BackPage(
      title: 'Vault settings',
      subtitle: app.activeVault?.name ?? 'vault',
      child: ListenableBuilder(
        listenable: app,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.fromLTRB(18, 6, 18, 40),
          children: [
            OutlinedButton.icon(
              icon: const Icon(Icons.lock_outline),
              label: const Text('Lock vault now'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppTheme.danger,
              ),
              onPressed: () {
                app.lock();
                Navigator.pushAndRemoveUntil(
                  context,
                  appRoute(AppScope.rootOf(context)),
                  (r) => false,
                );
              },
            ),
            const SizedBox(height: 22),
            _group(context, 'Security', [
              _row(
                context,
                Icons.vpn_key_outlined,
                'Change passphrase',
                detail: app.activeVault?.name,
                onTap: _changePassphrase,
              ),
              _row(
                context,
                Icons.fingerprint_outlined,
                'Biometric unlock',
                trailing: Switch(
                  value: app.biometricEnabled,
                  onChanged: (_) => _toggleBiometric(),
                ),
              ),
              _row(
                context,
                Icons.schedule,
                'Auto-lock after',
                detail: app.security.lockSeconds == 0
                    ? 'Immediately'
                    : '${app.security.lockSeconds}s',
                onTap: app.cycleTimeout,
              ),
              _row(
                context,
                Icons.lock_outline,
                'Hide codes',
                trailing: Switch(
                  value: app.security.hideCodes,
                  onChanged: (_) => app.toggleCodes(),
                ),
              ),
            ]),
            _group(context, 'Backup', [
              _row(
                context,
                Icons.backup_outlined,
                'Back up this vault',
                onTap: () => showBackupActions(context, vaultScope: true),
              ),
            ]),
            _appearanceGroup(context),
            _footer(context, countLabel(app.count, 'account')),
          ],
        ),
      ),
    );
  }

  Future<void> _changePassphrase() async {
    final app = AppScope.appOf(context);
    final id = app.activeId;
    bool stillOpen() => app.activeId == id && app.isUnlocked;
    final current = await askCredential(
      context,
      title: 'Enter current passphrase',
      message: 'Confirm access to this vault.',
    );
    if (current == null || !mounted || !stillOpen()) return;
    final next = await askCredential(
      context,
      title: 'Create a new passphrase',
      message:
          'Older backups remain protected by their original passphrase. Save '
          'the new passphrase somewhere safe.',
      create: true,
    );
    if (next == null || !mounted || !stillOpen()) return;
    await runAction(
      context,
      () => app.changePassphrase(current: current, next: next),
      done: 'Passphrase updated',
      failed: 'Could not change the passphrase',
    );
  }

  Future<void> _toggleBiometric() async {
    if (_changingBiometrics) return;
    final app = AppScope.appOf(context);
    _changingBiometrics = true;
    try {
      if (app.biometricEnabled) {
        await runAction(
          context,
          () => app.setBiometricEnabled(false),
          failed: 'Could not remove cached key',
        );
      } else {
        await offerBiometricUnlock(context, reportUnavailable: true);
      }
    } finally {
      _changingBiometrics = false;
    }
  }
}

/// A titled card of settings rows separated by dividers.
Widget _group(BuildContext context, String header, List<Widget> rows) {
  final theme = context.theme;
  return Padding(
    padding: const EdgeInsets.only(bottom: 22),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(6, 0, 6, 9),
          child: Text(
            header,
            style: theme.ui(
              size: 12,
              weight: FontWeight.w600,
              color: theme.dim,
              letterSpacing: 1,
            ),
          ),
        ),
        Material(
          color: theme.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppTheme.radius),
            side: BorderSide(color: theme.border),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              for (final (i, row) in rows.indexed) ...[
                if (i > 0) Divider(height: 1, color: theme.border),
                row,
              ],
            ],
          ),
        ),
      ],
    ),
  );
}

/// A settings row: accent icon, label, and a [detail] text, a [trailing]
/// control or, when tappable, a chevron.
Widget _row(
  BuildContext context,
  IconData icon,
  String label, {
  String? detail,
  Widget? trailing,
  VoidCallback? onTap,
}) {
  final theme = context.theme;
  return ListTile(
    onTap: onTap,
    leading: Icon(icon, size: 20, color: theme.accent),
    minLeadingWidth: 22,
    title: Text(label, style: theme.ui(size: 15.5)),
    trailing:
        trailing ??
        Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 8,
          children: [
            if (detail != null)
              Text(
                detail,
                style: theme.ui(
                  size: 14,
                  weight: FontWeight.w400,
                  color: theme.dim,
                ),
              ),
            if (onTap != null)
              Icon(Icons.chevron_right, size: 17, color: theme.dim),
          ],
        ),
  );
}

Widget _footer(BuildContext context, String count) {
  final theme = context.theme;
  return Center(
    child: Text(
      'Bitanon Authenticator · $count',
      style: theme.ui(size: 12, weight: FontWeight.w400, color: theme.dim),
    ),
  );
}

/// The Appearance group, whose row opens the theme, accent and countdown
/// sheet. The sheet follows its own changes while open.
Widget _appearanceGroup(BuildContext context) {
  final controller = AppScope.of(context).themeController;
  return _group(context, 'Appearance', [
    _row(
      context,
      Icons.wb_sunny_outlined,
      'Theme & accent',
      detail: context.theme.dark ? 'Dark' : 'Light',
      onTap: () => showAppSheet(
        context: context,
        title: 'Appearance',
        builder: (ctx) {
          final theme = ctx.theme;
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 18,
            children: [
              ChoiceField(
                label: 'Theme',
                value: theme.dark,
                options: const {true: 'Dark', false: 'Light'},
                onChanged: controller.setDark,
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 8,
                children: [
                  Text(
                    'Accent color',
                    style: theme.ui(
                      size: 12.5,
                      weight: FontWeight.w600,
                      color: theme.muted,
                    ),
                  ),
                  Row(
                    spacing: 12,
                    children: [
                      for (final c in kAccentOptions)
                        GestureDetector(
                          onTap: () => controller.setAccent(c),
                          child: Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(13),
                              border: Border.all(
                                color: theme.accent == c
                                    ? theme.text
                                    : Colors.transparent,
                                width: 2,
                              ),
                            ),
                            alignment: Alignment.center,
                            child: Container(
                              width: 28,
                              height: 28,
                              decoration: BoxDecoration(
                                color: c,
                                borderRadius: BorderRadius.circular(9),
                                boxShadow: [
                                  BoxShadow(
                                    color: c.withValues(alpha: 0.4),
                                    blurRadius: 10,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
              ChoiceField(
                label: 'Countdown',
                value: theme.countdown,
                options: const {
                  CountdownStyle.logo: 'Logo',
                  CountdownStyle.border: 'Border',
                  CountdownStyle.ring: 'Ring',
                  CountdownStyle.bar: 'Bar',
                },
                onChanged: controller.setCountdown,
              ),
            ],
          );
        },
      ),
    ),
  ]);
}
