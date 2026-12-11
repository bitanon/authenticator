import 'package:material_ui/material_ui.dart';

import '../../../logic/state/app_scope.dart';
import '../../../models/app_settings.dart';
import '../../../shared/actions.dart';
import '../../../shared/app_icons.dart';
import '../../../shared/overlays.dart';
import '../../../shared/prompts/passphrase_prompt.dart';
import '../../../utils/format.dart';
import '../settings_screen.dart';
import 'change_passphrase_prompt.dart';
import 'clock_row.dart';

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
        ActionRow(
          AppActions.lock,
          onTap: app.session.lock,
          subtitle: 'Locks every vault',
        ),
        ListTile(
          leading: const SettingIcon(AppIcon.passphrase),
          title: const Text('Change passphrase'),
          subtitle: const Text('The one passphrase for all your vaults'),
          trailing: const SettingTrailing(),
          onTap: () => changePassphrase(context),
        ),
        if (app.biometricSupported) const _BiometricSwitch(),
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
/// [current] chosen. Choosing closes the prompt; choosing [current] again
/// closes it with no change.
Future<Duration?> _chooseLockAfter(BuildContext context, Duration current) =>
    showAdaptive<Duration>(
      context,
      title: 'Auto-lock',
      message: 'Locks every vault after this long idle or in the background.',
      builder: (context) => RadioGroup<Duration>(
        groupValue: current,
        // Null when the current choice is tapped again.
        onChanged: (choice) => Navigator.pop(context, choice),
        child: Column(
          children: [
            for (final choice in AppSettings.lockChoices)
              RadioListTile<Duration>(
                value: choice,
                toggleable: true,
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
          ? _turnOn(context)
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

/// Offers to cache the app's key behind biometric unlock, once the device
/// is known to support it. Saving it asks for biometrics once.
Future<void> _turnOn(BuildContext context) async {
  final app = AppScope.appOf(context);
  await runAction(
    context,
    () => app.passphrase.enrollBiometric(() async {
      await app.passphrase.requireBiometric();
      if (!context.mounted) return false;
      final consent = await confirm(
        context,
        title: 'Turn on biometric unlock?',
        message:
            'Bitanon saves a copy of the key made from your passphrase in '
            "your device's secure storage, such as the Keychain, released "
            'only after a biometric check. Your passphrase is never stored. '
            'Turning it off in Settings removes the copy.',
        action: 'Turn on',
      );
      return consent && context.mounted;
    }),
  );
}
