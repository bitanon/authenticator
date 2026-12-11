import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../logic/state/app_scope.dart';
import '../models/app_error.dart';
import 'app_icons.dart';
import 'overlays.dart';
import 'theme/app_theme.dart';
import 'theme/tokens.dart';

/// A form with the app's rules: Enter in a field submits through [submit],
/// Esc closes the page or prompt, errors show after the first attempt, and
/// the fields lock while [onSubmit] runs. An [AppError] from [onSubmit]
/// shows in [FormErrorText].
class AppForm extends StatefulWidget {
  const AppForm({super.key, required this.onSubmit, required this.child});

  /// Runs once the fields are valid.
  final Future<void> Function() onSubmit;
  final Widget child;

  static AppFormState of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_FormScope>()!.state;

  @override
  State<AppForm> createState() => AppFormState();
}

class AppFormState extends State<AppForm> {
  final _key = GlobalKey<FormState>();
  var _attempted = false;
  var _busy = false;
  String? _error;

  bool get busy => _busy;
  String? get error => _error;

  Future<void> submit() async {
    if (_busy) return;
    setState(() {
      _attempted = true;
      _error = null;
    });
    if (!(_key.currentState?.validate() ?? false)) return;
    await run(widget.onSubmit);
  }

  /// Runs [action] as the form's submit, busy state and errors included,
  /// without checking the fields: for another way to submit, such as a
  /// biometric check in place of a passphrase.
  Future<void> run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } on AppError catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (error) {
      if (mounted) showSnack(context, AppError.messageFor(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => _FormScope(
    state: this,
    busy: _busy,
    error: _error,
    child: CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): () =>
            Navigator.maybePop(context),
      },
      child: Form(
        key: _key,
        autovalidateMode: _attempted
            ? AutovalidateMode.onUserInteraction
            : AutovalidateMode.disabled,
        onChanged: () {
          // Typing is activity, which an on-screen keyboard doesn't report.
          AppScope.appOf(context).session.autoLock.touch();
          if (_error != null) setState(() => _error = null);
        },
        child: IgnorePointer(ignoring: _busy, child: widget.child),
      ),
    ),
  );
}

class _FormScope extends InheritedWidget {
  const _FormScope({
    required this.state,
    required this.busy,
    required this.error,
    required super.child,
  });

  final AppFormState state;
  final bool busy;
  final String? error;

  @override
  bool updateShouldNotify(_FormScope old) =>
      busy != old.busy || error != old.error;
}

/// The form's error, when submitting failed.
class FormErrorText extends StatelessWidget {
  const FormErrorText({super.key});

  @override
  Widget build(BuildContext context) {
    final error = AppForm.of(context).error;
    if (error == null) return const SizedBox.shrink();
    final theme = context.theme;
    return Semantics(
      liveRegion: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: Space.sm,
        children: [
          Icon(AppIcon.warning.data, size: IconSizes.sm, color: theme.danger),
          Expanded(
            child: Text(
              error,
              style: theme.secondary.copyWith(color: theme.danger),
            ),
          ),
        ],
      ),
    );
  }
}

/// The form's main button. It shows a spinner and ignores taps while the
/// form is busy.
class SubmitButton extends StatelessWidget {
  const SubmitButton(this.label, {super.key, this.icon});

  final String label;
  final AppIcon? icon;

  @override
  Widget build(BuildContext context) {
    final form = AppForm.of(context);
    return FilledButton.icon(
      onPressed: form.busy ? null : form.submit,
      icon: _ButtonIcon(icon: icon, busy: form.busy),
      label: Text(label),
    );
  }
}

/// A button for a slow action outside a form. It shows a spinner and
/// ignores taps while [onPressed] runs, and reports a failure.
class BusyButton extends StatefulWidget {
  const BusyButton({
    super.key,
    required this.label,
    this.icon,
    required this.onPressed,
    this.outlined = false,
  });

  final String label;
  final AppIcon? icon;
  final Future<void> Function()? onPressed;
  final bool outlined;

  @override
  State<BusyButton> createState() => _BusyButtonState();
}

class _BusyButtonState extends State<BusyButton> {
  var _busy = false;

  Future<void> _run() async {
    final action = widget.onPressed;
    if (_busy || action == null) return;
    setState(() => _busy = true);
    await runAction(context, action);
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final onPressed = _busy || widget.onPressed == null ? null : _run;
    final icon = _ButtonIcon(icon: widget.icon, busy: _busy);
    final label = Text(widget.label);
    return widget.outlined
        ? OutlinedButton.icon(onPressed: onPressed, icon: icon, label: label)
        : FilledButton.icon(onPressed: onPressed, icon: icon, label: label);
  }
}

class _ButtonIcon extends StatelessWidget {
  const _ButtonIcon({required this.icon, required this.busy});

  final AppIcon? icon;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    if (busy) {
      return const SizedBox.square(
        dimension: IconSizes.sm,
        child: CircularProgressIndicator(strokeWidth: 2),
      );
    }
    return switch (icon) {
      final icon? => Icon(icon.data),
      null => const SizedBox.shrink(),
    };
  }
}
