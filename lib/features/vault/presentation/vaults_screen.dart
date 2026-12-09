import 'package:material_ui/material_ui.dart';

import '../../../app/app.dart';
import '../../../shared/overlays.dart';
import '../../../shared/theme.dart';
import '../../../shared/util.dart';
import '../../../shared/widgets.dart';
import '../../backup/presentation/backup_actions.dart';
import '../../settings/presentation/settings_screen.dart';
import '../../unlock/presentation/credential_prompt.dart';
import '../../unlock/presentation/setup_flow.dart';
import '../../unlock/presentation/unlock_screen.dart';
import '../application/vault_session.dart';
import '../domain/vault.dart';
import 'vault_merge_sheet.dart';
import 'vault_name_sheet.dart';
import 'vault_screen.dart';

/// A stable accent color for a vault id, so its tile keeps the same identity.
Color vaultColor(String id) => stableColor(id, kAccentOptions);

/// The landing screen: lists every vault and lets the user open, create,
/// rename, merge or delete one. Shown as the root whenever a vault exists.
class VaultsScreen extends StatefulWidget {
  const VaultsScreen({super.key});

  @override
  State<VaultsScreen> createState() => _VaultsScreenState();
}

class _VaultsScreenState extends State<VaultsScreen> {
  void _open(String id) {
    final app = AppScope.appOf(context);
    final unlocked = app.isUnlocked && app.activeId == id;
    Navigator.push(
      context,
      appRoute(unlocked ? const VaultScreen() : UnlockScreen(vaultId: id)),
    );
  }

  Future<void> _create() async {
    final name = await showVaultNameSheet(
      context: context,
      title: 'New vault',
      actionLabel: 'Continue',
      existing: AppScope.appOf(context).vaults.map((v) => v.name),
    );
    if (name == null || !mounted) return;
    await createVaultWithPassphrase(context, name);
  }

  Future<void> _rename(VaultRecord record) async {
    final app = AppScope.appOf(context);
    final name = await showVaultNameSheet(
      context: context,
      title: 'Rename vault',
      actionLabel: 'Save name',
      initial: record.name,
      existing: app.vaults.where((v) => v.id != record.id).map((v) => v.name),
    );
    if (name == null || !mounted) return;
    await runAction(
      context,
      () => app.renameVault(record.id, name),
      failed: 'Could not rename the vault',
    );
  }

  Future<void> _merge(VaultRecord source) async {
    final app = AppScope.appOf(context);
    final targets = app.vaults.where((v) => v.id != source.id).toList();
    if (targets.isEmpty) {
      return showAppToast(context, 'No other vault to merge into');
    }
    final prompts = VaultMergePrompts(context: context);
    final target = await prompts.chooseDestination(source, targets);
    if (target == null || !mounted) return;
    var merged = false;
    final done = await runAction(context, () async {
      // Both vaults must open before the source is removed.
      if (!await prompts.confirmLocalMerge(source, target)) return;
      final to = await requestVaultAccess(app, prompts, target);
      if (to == null) return;
      final from = await requestVaultAccess(
        app,
        prompts,
        source,
        destination: false,
      );
      if (from == null) return;
      await app.mergeVaults(source: from, target: to);
      merged = true;
    }, failed: 'Could not merge the vault');
    if (!done || !mounted) return;
    showAppToast(
      context,
      merged ? 'Merged into ${target.name}' : 'Vaults kept separate',
    );
  }

  Future<void> _delete(VaultRecord record) async {
    final app = AppScope.appOf(context);
    final passphrase = await askCredential(
      context,
      title: 'Delete "${record.name}"?',
      message:
          'Enter the vault passphrase to permanently delete this vault and '
          'its accounts.',
      action: 'Delete',
    );
    if (passphrase == null || !mounted) return;
    final navigator = Navigator.of(context);
    var ok = false;
    final done = await runAction(
      context,
      () async => ok = await app.deleteVault(record.id, passphrase),
      failed: 'Could not delete the vault',
    );
    if (!done || !mounted) return;
    if (!ok) {
      return showAppToast(context, 'Could not verify the vault passphrase');
    }
    showAppToast(context, '${record.name} deleted');
    if (!app.hasVaults) {
      navigator.pushAndRemoveUntil(
        appRoute(const SetupFlow(showOnboarding: false)),
        (_) => false,
      );
    }
  }

  void _menu(VaultRecord record) {
    showAppSheet(
      context: context,
      title: record.name,
      builder: (ctx) {
        final theme = ctx.theme;
        Widget row(
          IconData icon,
          String label,
          void Function(VaultRecord) action, {
          bool danger = false,
        }) {
          final color = danger ? AppTheme.danger : theme.text;
          return ListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 4,
              vertical: 3,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            leading: IconWell(
              icon: icon,
              color: danger ? color : null,
              size: 38,
            ),
            title: Text(
              label,
              style: theme.ui(
                size: 15.5,
                weight: FontWeight.w600,
                color: color,
              ),
            ),
            trailing: Icon(Icons.chevron_right, size: 18, color: theme.muted),
            onTap: () {
              Navigator.pop(ctx);
              action(record);
            },
          );
        }

        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            row(Icons.edit_outlined, 'Rename', _rename),
            row(Icons.merge_type, 'Merge into…', _merge),
            row(Icons.delete_outline, 'Delete vault', _delete, danger: true),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final app = AppScope.appOf(context);
    return GradientScaffold(
      maxWidth: 740,
      child: ListenableBuilder(
        listenable: app,
        builder: (context, _) => PopScope(
          canPop: Navigator.of(context).canPop(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: ListView(
                  padding: EdgeInsets.zero,
                  children: [
                    _header(theme, app.vaults.length),
                    for (final record in app.vaults)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
                        child: _VaultCard(
                          record: record,
                          active: record.id == app.activeId,
                          unlocked: app.isUnlocked && record.id == app.activeId,
                          accountCount: record.id == app.activeId
                              ? app.count
                              : 0,
                          onOpen: () => _open(record.id),
                          onMenu: () => _menu(record),
                        ),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                child: FilledButton.icon(
                  icon: const Icon(Icons.add),
                  label: const Text('New vault'),
                  onPressed: _create,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _header(AppTheme theme, int count) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const IconWell(icon: Icons.security_rounded),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Bitanon',
                style: theme.ui(
                  size: 18,
                  weight: FontWeight.w700,
                  letterSpacing: -0.5,
                ),
              ),
            ),
            IconSquareButton(
              tooltip: 'Back up or restore vaults',
              icon: Icons.backup_outlined,
              onTap: () => showBackupActions(context),
            ),
            const SizedBox(width: 9),
            IconSquareButton(
              tooltip: 'Settings',
              icon: Icons.settings_outlined,
              onTap: () =>
                  Navigator.push(context, appRoute(const SettingsScreen())),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Divider(height: 1, color: theme.border),
        const SizedBox(height: 32),
        Semantics(
          header: true,
          child: Text(
            'Your vaults',
            style: theme.ui(
              size: 36,
              weight: FontWeight.w700,
              letterSpacing: -1.2,
            ),
          ),
        ),
        const SizedBox(height: 5),
        Text(
          '${countLabel(count, 'vault')} on this device',
          style: theme.ui(size: 14, color: theme.muted),
        ),
      ],
    ),
  );
}

class _VaultCard extends StatelessWidget {
  final VaultRecord record;
  final bool active;
  final bool unlocked;
  final int accountCount;
  final VoidCallback onOpen;
  final VoidCallback onMenu;

  const _VaultCard({
    required this.record,
    required this.active,
    required this.unlocked,
    required this.accountCount,
    required this.onOpen,
    required this.onMenu,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final color = vaultColor(record.id);
    final badge = theme.dark
        ? Color.lerp(color, Colors.white, 0.5)!
        : Color.lerp(color, Colors.black, 0.55)!;
    return Material(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(
          color: Color.alphaBlend(color.withValues(alpha: 0.14), theme.border),
        ),
      ),
      color: theme.surface,
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              theme.surface,
              Color.lerp(theme.surface, color, theme.dark ? 0.10 : 0.06)!,
            ],
          ),
        ),
        child: Stack(
          alignment: Alignment.centerRight,
          children: [
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: _Engraving(
                    color.withValues(alpha: theme.dark ? 0.12 : 0.10),
                  ),
                ),
              ),
            ),
            Row(
              children: [
                Expanded(
                  child: InkWell(
                    onTap: onOpen,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(18, 22, 4, 22),
                      child: Row(
                        spacing: 14,
                        children: [
                          MonogramTile(
                            text: record.name,
                            color: color,
                            size: 48,
                            radius: 14,
                          ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              spacing: 5,
                              children: [
                                Text(
                                  record.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.ui(
                                    size: 18,
                                    weight: FontWeight.w600,
                                  ),
                                ),
                                Row(
                                  spacing: 5,
                                  children: [
                                    Icon(
                                      unlocked
                                          ? Icons.lock_open_rounded
                                          : Icons.lock_outline,
                                      size: 13,
                                      color: theme.muted,
                                    ),
                                    Flexible(
                                      child: Text(
                                        unlocked
                                            ? countLabel(
                                                accountCount,
                                                'account',
                                              )
                                            : 'Locked',
                                        style: theme.secondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                if (active && MediaQuery.sizeOf(context).width >= 360)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: badge.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      unlocked ? 'Open' : 'Last used',
                      style: theme.ui(
                        size: 11.5,
                        weight: FontWeight.w600,
                        color: badge,
                      ),
                    ),
                  ),
                IconButton(
                  tooltip: 'Options for ${record.name}',
                  icon: Icon(Icons.more_vert, size: 20, color: theme.muted),
                  onPressed: onMenu,
                ),
                const SizedBox(width: 4),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Fine curves at the trailing edge give each vault its own tinted surface.
class _Engraving extends CustomPainter {
  final Color color;
  const _Engraving(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.width * 0.32;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8
      ..color = color;
    canvas.translate(size.width, 0);
    for (var i = 0; i < 8; i++) {
      final inset = width * i / 15;
      final path = Path()
        ..moveTo(-width + inset, size.height + 2)
        ..cubicTo(
          -width * 0.40 + inset,
          size.height * 0.88,
          -width * 0.72 + inset,
          size.height * 0.18,
          inset,
          -2,
        );
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(_Engraving oldDelegate) => oldDelegate.color != color;
}

/// A vault's monogram with a caption above its name.
class VaultIdentity extends StatelessWidget {
  final String label, name, id;
  const VaultIdentity({
    super.key,
    required this.label,
    required this.name,
    required this.id,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    return Row(
      spacing: 12,
      children: [
        MonogramTile(text: name, color: vaultColor(id), size: 36, radius: 11),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 2,
            children: [
              Text(label, style: theme.ui(size: 12, color: theme.muted)),
              Text(name, style: theme.title),
            ],
          ),
        ),
      ],
    );
  }
}
