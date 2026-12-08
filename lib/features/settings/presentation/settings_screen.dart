import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../app/app_scope.dart';
import '../../../app/router.dart';
import '../../../shared/theme/app_theme.dart';
import '../../../shared/widgets/buttons.dart';
import '../../../shared/widgets/gradient_scaffold.dart';
import '../../../shared/widgets/screen_header.dart';
import '../../../shared/widgets/toast.dart';
import '../../backup/presentation/backup_actions.dart';
import '../../unlock/presentation/unlock_screen.dart';
import 'appearance_sheet.dart';
import 'security_settings.dart';
import 'settings_widgets.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  @override
  Widget build(BuildContext context) {
    final theme = AppScope.themeOf(context);
    final app = AppScope.appOf(context);

    return GradientScaffold(
      theme: theme,
      child: ListenableBuilder(
        listenable: app,
        builder: (context, _) {
          return Column(
            children: [
              ScreenHeader(
                theme: theme,
                title: 'Settings',
                onBack: () => Navigator.pop(context),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(18, 6, 18, 40),
                  children: [
                    SecuritySettings(),
                    SettingsGroup(
                      theme: theme,
                      header: 'Backup',
                      rows: [
                        SettingsRow(
                          theme: theme,
                          icon: 'cloudUp',
                          label: 'Back up or restore vault',
                          onTap: () => showBackupActions(context),
                          last: true,
                        ),
                      ],
                    ),
                    SettingsGroup(
                      theme: theme,
                      header: 'Appearance',
                      rows: [
                        SettingsRow(
                          theme: theme,
                          icon: 'sun',
                          label: 'Theme & accent',
                          detail: theme.dark ? 'Dark' : 'Light',
                          onTap: () => showAppearanceSheet(context, theme),
                          last: true,
                        ),
                      ],
                    ),
                    SettingsGroup(
                      theme: theme,
                      header: 'About',
                      rows: [
                        SettingsRow(
                          theme: theme,
                          icon: 'shield',
                          label: 'Encryption',
                          detailWidget: _link(
                            theme,
                            'cipherlib',
                            'https://bitanon.dev/cipherlib/',
                          ),
                        ),
                        SettingsRow(
                          theme: theme,
                          icon: 'clock',
                          label: 'Code engine',
                          detailWidget: _link(
                            theme,
                            'hashlib',
                            'https://bitanon.dev/hashlib/',
                          ),
                        ),
                        SettingsRow(
                          theme: theme,
                          icon: 'info',
                          label: 'Version',
                          detail: '1.0.0',
                          last: true,
                        ),
                      ],
                    ),
                    GhostButton(
                      theme: theme,
                      icon: 'lock',
                      label: 'Lock vault now',
                      color: AppTheme.danger,
                      onPressed: () {
                        app.lock();
                        Navigator.pushAndRemoveUntil(
                          context,
                          appRoute(const UnlockScreen()),
                          (r) => false,
                        );
                      },
                    ),
                    const SizedBox(height: 22),
                    Center(
                      child: Text(
                        'Bitanon Authenticator · ${app.count} accounts secured',
                        style: theme.ui(
                          size: 12,
                          weight: FontWeight.w400,
                          color: theme.dim,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _link(AppTheme theme, String label, String url) {
    return GestureDetector(
      onTap: () async {
        final uri = Uri.parse(url);
        if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
          if (mounted) showAppToast(context, theme, 'Could not open $label');
        }
      },
      child: Text(
        label,
        style: theme.ui(size: 14, weight: FontWeight.w600, color: theme.accent),
      ),
    );
  }
}
