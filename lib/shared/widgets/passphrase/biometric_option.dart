import 'package:material_ui/material_ui.dart';

import '../../app_icons.dart';
import '../../forms.dart';

/// Use biometrics, under a passphrase field: runs [onPassed] as the form's
/// submit, in place of the passphrase, with its busy state and errors.
class BiometricOption extends StatelessWidget {
  const BiometricOption({super.key, required this.onPassed});

  /// Does what the passphrase would, with a biometric check instead.
  final Future<void> Function() onPassed;

  @override
  Widget build(BuildContext context) {
    final form = AppForm.of(context);
    return OutlinedButton.icon(
      icon: Icon(AppIcon.biometric.data),
      label: const Text('Use biometrics'),
      onPressed: form.busy ? null : () => form.run(onPassed),
    );
  }
}
