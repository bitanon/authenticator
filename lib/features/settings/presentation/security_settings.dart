import 'package:material_ui/material_ui.dart';

import '../../../app/app_scope.dart';
import '../../../app/router.dart';
import '../../../shared/theme/app_theme.dart';
import '../../../shared/widgets/buttons.dart';
import '../../../shared/widgets/toast.dart';
import '../../unlock/data/biometric.dart';
import '../../unlock/presentation/pin/pin_screen.dart';
import '../../vault/application/app_controller.dart';
import 'settings_widgets.dart';

class SecuritySettings extends StatefulWidget {
  const SecuritySettings({super.key});
  @override
  State<SecuritySettings> createState() => _SecuritySettingsState();
}

class _SecuritySettingsState extends State<SecuritySettings> {
  @override
  Widget build(BuildContext context) {
    final app = AppScope.appOf(context);
    final theme = AppScope.themeOf(context);
    return SettingsGroup(
      theme: theme,
      header: 'Security',
      rows: [
        SettingsRow(
          theme: theme,
          icon: 'key',
          label: 'Change PIN',
          onTap: _changePin,
        ),
        SettingsRow(
          theme: theme,
          icon: 'faceid',
          label: 'Biometric unlock',
          right: AppToggle(
            theme: theme,
            value: app.biometricEnabled,
            onChanged: () => _toggleBiometric(app, theme),
          ),
        ),

        SettingsRow(
          theme: theme,
          icon: 'clock',
          label: 'Auto-lock after leaving',
          detail: app.security.lockSeconds == 0
              ? 'Immediately'
              : '${app.security.lockSeconds}s',
          onTap: app.cycleTimeout,
        ),
        SettingsRow(
          theme: theme,
          icon: 'lock',
          label: 'Hide codes in vault',
          right: AppToggle(
            theme: theme,
            value: app.security.hideCodes,
            onChanged: app.toggleCodes,
          ),
          last: true,
        ),
      ],
    );
  }

  Future<void> _toggleBiometric(AppController app, AppTheme theme) async {
    if (app.biometricEnabled) {
      await app.setBiometricEnabled(false);
      return;
    }
    if (!await Biometric.instance.isAvailable()) {
      if (mounted) {
        showAppToast(context, theme, 'No biometrics enrolled on this device');
      }
      return;
    }
    if (!await Biometric.instance.authenticate(
      reason: 'Enable biometric unlock',
    )) {
      return;
    }
    await app.setBiometricEnabled(true);
    if (mounted) showAppToast(context, theme, 'Biometric unlock enabled');
  }

  void _changePin() {
    String firstPin = '';
    Navigator.push(
      context,
      appRoute(
        PinScreen(
          mode: PinMode.create,
          onCancel: () => Navigator.pop(context),
          onComplete: (pin) async {
            firstPin = pin;
            Navigator.push(
              context,
              appRoute(
                PinScreen(
                  mode: PinMode.confirm,
                  onCancel: () => Navigator.pop(context),
                  onComplete: (pin2) async {
                    if (pin2 != firstPin) return false;
                    final app = AppScope.appOf(context);
                    final theme = AppScope.themeOf(context);
                    final nav = Navigator.of(context);
                    await app.changePin(pin2);
                    if (!mounted) return true;
                    nav.pop(); // confirm
                    nav.pop(); // create
                    showAppToast(context, theme, 'PIN updated');
                    return true;
                  },
                ),
              ),
            );
            return true;
          },
        ),
      ),
    );
  }
}
