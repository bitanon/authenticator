import 'package:material_ui/material_ui.dart';

import '../models/app_error.dart';
import 'layout.dart';
import 'theme/app_theme.dart';
import 'theme/tokens.dart';

/// Opens a prompt with [title], an optional [message] and the built body:
/// a bottom sheet on compact windows and a dialog on wider ones.
Future<T?> showAdaptive<T>(
  BuildContext context, {
  required String title,
  String? message,
  Widget? leading,
  String? subtitle,
  required WidgetBuilder builder,
}) {
  Widget prompt({bool sheet = false}) => _Prompt(
    title: title,
    message: message,
    leading: leading,
    subtitle: subtitle,
    sheet: sheet,
    builder: builder,
  );
  if (context.windowSize == WindowSize.compact) {
    return showModalBottomSheet<T>(
      context: context,
      // On the app's navigator, as dialogs are, so a lock closes it: the
      // shell's navigator keeps its first page through a lock.
      useRootNavigator: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => prompt(sheet: true),
    );
  }
  return showDialog<T>(
    context: context,
    builder: (context) => Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: prompt(),
      ),
    ),
  );
}

class _Prompt extends StatelessWidget {
  const _Prompt({
    required this.title,
    required this.message,
    required this.builder,
    this.leading,
    this.subtitle,
    this.sheet = false,
  });

  final String title;
  final String? message;
  final WidgetBuilder builder;
  final Widget? leading;
  final String? subtitle;
  final bool sheet;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        Space.xl,
        sheet ? 0 : Space.xl,
        Space.xl,
        Space.xl + (sheet ? keyboard + navigationInset(context) : 0),
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: Space.md,
          children: [
            _PromptTitle(title: title, leading: leading, subtitle: subtitle),
            if (message case final message?) Text(message, style: theme.body),
            Builder(builder: builder),
          ],
        ),
      ),
    );
  }
}

/// A prompt's title, with an optional [leading] widget and a [subtitle]
/// under the title.
class _PromptTitle extends StatelessWidget {
  const _PromptTitle({required this.title, this.leading, this.subtitle});

  final String title;
  final Widget? leading;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final heading = Semantics(
      container: true,
      header: true,
      child: Text(title, style: theme.headline),
    );
    if (leading == null && subtitle == null) return heading;
    return Row(
      spacing: Space.md,
      children: [
        ?leading,
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: Space.xs,
            children: [
              heading,
              if (subtitle case final subtitle?)
                Text(subtitle, style: theme.secondary),
            ],
          ),
        ),
      ],
    );
  }
}

/// The buttons at the end of a prompt: Cancel, then [primary].
class PromptButtons extends StatelessWidget {
  const PromptButtons({
    super.key,
    required this.primary,
    this.cancel,
    this.focusCancel = false,
  });

  final Widget primary;

  /// Whether Cancel takes the focus, so Enter can't confirm by accident.
  final bool focusCancel;

  /// Closes the prompt. Defaults to popping it with no result.
  final VoidCallback? cancel;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: Space.md),
    child: OverflowBar(
      alignment: MainAxisAlignment.end,
      overflowAlignment: OverflowBarAlignment.end,
      spacing: Space.sm,
      overflowSpacing: Space.sm,
      children: [
        TextButton(
          autofocus: focusCancel,
          onPressed: cancel ?? () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        primary,
      ],
    ),
  );
}

/// Asks before an action. The button is named after the [action], and
/// [destructive] colors it for an action that can't be undone. Resolves
/// true only when [action] is chosen.
Future<bool> confirm(
  BuildContext context, {
  required String title,
  required String message,
  required String action,
  bool destructive = false,
}) async {
  final confirmed = await showAdaptive<bool>(
    context,
    title: title,
    message: message,
    builder: (context) {
      final theme = context.theme;
      return PromptButtons(
        focusCancel: destructive,
        primary: FilledButton(
          autofocus: !destructive,
          style: destructive
              ? FilledButton.styleFrom(
                  backgroundColor: theme.danger,
                  foregroundColor: theme.onDanger,
                )
              : null,
          onPressed: () => Navigator.pop(context, true),
          child: Text(action),
        ),
      );
    },
  );
  return confirmed == true;
}

/// Shows [message] at the bottom of the window. With [onAction], it offers
/// [action] (Undo by default) for a little longer.
void showSnack(
  BuildContext context,
  String message, {
  String action = 'Undo',
  VoidCallback? onAction,
}) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  final wide = context.windowSize != WindowSize.compact;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        width: wide ? 420 : null,
        duration: onAction == null ? Motion.message : Motion.undo,
        // A snackbar with an action stays until dismissed unless told not
        // to. Undo goes away on time; what it undoes stays recoverable.
        persist: false,
        action: onAction == null
            ? null
            : SnackBarAction(label: action, onPressed: onAction),
      ),
    );
}

/// Runs [action] and reports the outcome: [done] when it completes, if
/// given, or the error's message when it throws. Returns whether it
/// completed.
Future<bool> runAction(
  BuildContext context,
  Future<void> Function() action, {
  String? done,
}) async {
  try {
    await action();
  } catch (error) {
    if (context.mounted) showSnack(context, AppError.messageFor(error));
    return false;
  }
  if (done != null && context.mounted) showSnack(context, done);
  return true;
}
