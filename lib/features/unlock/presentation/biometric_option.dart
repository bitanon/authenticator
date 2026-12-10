import 'package:material_ui/material_ui.dart';

import '../../../app/app_scope.dart';
import '../../../shared/app_icons.dart';
import '../../../shared/forms.dart';
import '../data/secure_key_store.dart';

/// Whether vault [id] can be proved with a biometric check in place of its
/// passphrase: it is in use and its biometric unlock is on.
bool biometricsReady(BuildContext context, String? id) {
  if (id == null || !SecureKeyStore.supportsBiometricCache) return false;
  final vault = AppScope.appOf(context).vaultById(id);
  return vault != null && vault.biometric && !vault.isArchived;
}

/// Use biometrics, under a passphrase field: runs [onPassed] as the form's
/// submit, in place of the passphrase, with its busy state and errors. In a
/// form with more fields, [label] names the action, such as "Change with
/// biometrics".
class BiometricOption extends StatelessWidget {
  const BiometricOption({
    super.key,
    required this.onPassed,
    this.label = 'Use biometrics',
  });

  /// Does what the passphrase would, with a biometric check instead.
  final Future<void> Function() onPassed;
  final String label;

  @override
  Widget build(BuildContext context) {
    final form = AppForm.of(context);
    return OutlinedButton.icon(
      icon: Icon(AppIcon.biometric.data),
      label: Text(label),
      onPressed: form.busy ? null : () => form.run(onPassed),
    );
  }
}
