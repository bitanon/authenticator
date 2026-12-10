import 'package:material_ui/material_ui.dart';

import '../../logic/state/app_scope.dart';
import '../../shared/app_icons.dart';
import '../../shared/forms.dart';
import '../../shared/theme/tokens.dart';
import '../../shared/widgets/passphrase/biometric_switch.dart';
import '../../shared/widgets/passphrase/new_passphrase_fields.dart';

/// Sets the app's one passphrase on first run, with biometric unlock where
/// the device offers it. The app then holds one vault, Personal.
class SetUpForm extends StatefulWidget {
  const SetUpForm({super.key});

  @override
  State<SetUpForm> createState() => _SetUpFormState();
}

class _SetUpFormState extends State<SetUpForm> {
  final _passphrase = TextEditingController();
  var _biometric = false;

  @override
  void dispose() {
    _passphrase.dispose();
    super.dispose();
  }

  /// With biometric unlock on, the passphrase is set only once its check
  /// passes. Otherwise the form stays, with the error.
  Future<void> _setUp() async {
    // Closing the keyboard gives the biometric check the screen.
    if (_biometric) FocusManager.instance.primaryFocus?.unfocus();
    await AppScope.appOf(
      context,
    ).passphrase.setUp(_passphrase.text, biometric: _biometric);
  }

  @override
  Widget build(BuildContext context) => AppForm(
    onSubmit: _setUp,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.md,
      children: [
        NewPassphraseFields(
          controller: _passphrase,
          autofocus: true,
        ),
        if (AppScope.appOf(context).biometricSupported)
          BiometricSwitch(
            value: _biometric,
            onChanged: (on) => setState(() => _biometric = on),
          ),
        const FormErrorText(),
        const SubmitButton('Set passphrase', icon: AppIcon.lock),
      ],
    ),
  );
}
