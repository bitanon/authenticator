import 'package:material_ui/material_ui.dart';

import '../../../logic/state/app_scope.dart';
import '../../app_icons.dart';
import '../../overlays.dart';

/// The biometric unlock switch of a form that sets the passphrase: first
/// run and Change passphrase. Show it only where the app's
/// `biometricSupported` is true. Turning it on first checks that the device
/// has biometrics.
class BiometricSwitch extends StatelessWidget {
  const BiometricSwitch({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final bool value;
  final ValueChanged<bool> onChanged;

  Future<void> _set(BuildContext context, bool on) async {
    final app = AppScope.appOf(context);
    if (on && !await runAction(context, app.passphrase.requireBiometric)) {
      return;
    }
    if (context.mounted) onChanged(on);
  }

  @override
  Widget build(BuildContext context) => SwitchListTile(
    contentPadding: EdgeInsets.zero,
    value: value,
    onChanged: (on) => _set(context, on),
    secondary: Icon(AppIcon.biometric.data),
    title: const Text('Biometric unlock'),
    subtitle: const Text(
      'Unlock Bitanon with your fingerprint or face. The key stays in your '
      "device's secure storage.",
    ),
  );
}
