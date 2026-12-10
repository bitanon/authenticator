import 'package:material_ui/material_ui.dart';

import '../../../app/app_actions.dart';
import '../../../app/app_scope.dart';
import '../../../shared/app_icons.dart';
import '../../../shared/format.dart';
import '../../../shared/overlays.dart';
import '../../unlock/data/secure_key_store.dart';
import '../../unlock/presentation/credential_prompt.dart';
import '../domain/app_settings.dart';
import 'change_passphrase_form.dart';
import 'clock_row.dart';
import 'settings_screen.dart';

/// Locking, the passphrase and biometric unlock, auto-lock, and whether
/// codes follow network time. All of them cover every vault.
class SecuritySection extends StatelessWidget {
  const SecuritySection({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.appOf(context);
    final settings = app.settings;
    void save(AppSettings next) =>
        runAction(context, () => app.updateSettings(next));
    return SettingsCard(
      children: [
        ListTile(
          leading: SettingIcon(AppActions.lock.icon),
          title: Text(AppActions.lock.label),
          subtitle: const Text('Locks every vault'),
          trailing: const SettingTrailing(),
          onTap: app.session.lock,
        ),
        ListTile(
          leading: const SettingIcon(AppIcon.passphrase),
          title: const Text('Change passphrase'),
          subtitle: const Text('The one passphrase for all your vaults'),
          trailing: const SettingTrailing(),
          onTap: () => changePassphrase(context),
        ),
        if (SecureKeyStore.supportsBiometricCache) const _BiometricSwitch(),
        ListTile(
          leading: const SettingIcon(AppIcon.timer),
          title: const Text('Auto-lock'),
          subtitle: const Text('When idle or in the background'),
          trailing: SettingTrailing(value: durationLabel(settings.lockAfter)),
          onTap: () async {
            final choice = await _chooseLockAfter(context, settings.lockAfter);
            if (choice != null) save(settings.copyWith(lockAfter: choice));
          },
        ),
        SwitchListTile(
          secondary: const SettingIcon(AppIcon.lockTimer),
          title: const Text('Lock when leaving the app'),
          subtitle: const Text('Locks as soon as you switch away'),
          value: settings.lockOnLeave,
          onChanged: (on) => save(settings.copyWith(lockOnLeave: on)),
        ),
        const ClockRow(),
      ],
    );
  }
}

/// Asks how long a vault stays open while idle or in the background, with
/// [current] chosen. Choosing closes the prompt.
Future<Duration?> _chooseLockAfter(BuildContext context, Duration current) =>
    showAdaptive<Duration>(
      context,
      title: 'Auto-lock',
      message: 'Locks every vault after this long idle or in the background.',
      builder: (context) => RadioGroup<Duration>(
        groupValue: current,
        onChanged: (choice) => Navigator.pop(context, choice),
        child: Column(
          children: [
            for (final choice in AppSettings.lockChoices)
              RadioListTile<Duration>(
                value: choice,
                autofocus: choice == current,
                title: Text(spokenDuration(choice)),
              ),
          ],
        ),
      ),
    );

/// Biometric unlock. Turning it off asks for the passphrase.
class _BiometricSwitch extends StatelessWidget {
  const _BiometricSwitch();

  @override
  Widget build(BuildContext context) {
    final app = AppScope.appOf(context);
    return SwitchListTile(
      secondary: const SettingIcon(AppIcon.biometric),
      title: const Text('Biometric unlock'),
      value: app.biometricEnabled,
      onChanged: (on) => on
          ? offerBiometricUnlock(context, reportUnavailable: true)
          : askPassphrase(
              context,
              title: 'Turn off biometric unlock?',
              message:
                  'Enter your passphrase to turn it off. The copy of its key '
                  'is removed from this device.',
              action: 'Turn off',
              icon: AppIcon.biometric,
              onSubmit: app.passphrase.disableBiometric,
            ),
    );
  }
}
