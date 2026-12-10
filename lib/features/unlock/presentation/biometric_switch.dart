import 'package:material_ui/material_ui.dart';

import '../../../shared/app_icons.dart';
import '../../../shared/overlays.dart';
import '../data/secure_key_store.dart';

/// The biometric unlock switch of a form that sets a vault's passphrase:
/// Create vault and Change passphrase. Show it only where
/// [SecureKeyStore.supportsBiometricCache]. Turning it on first checks that
/// the device has biometrics.
class BiometricSwitch extends StatelessWidget {
  const BiometricSwitch({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final bool value;
  final ValueChanged<bool> onChanged;

  Future<void> _set(BuildContext context, bool on) async {
    if (on && !await Biometric.instance.isAvailable()) {
      if (context.mounted) {
        showSnack(context, 'Biometric unlock is unavailable on this device.');
      }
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
    title: const Text('Unlock with biometrics'),
    subtitle: const Text(
      'Open this vault with your fingerprint or face. Its key stays in your '
      "device's secure storage.",
    ),
  );
}
