import 'package:material_ui/material_ui.dart';

import '../../logic/state/app_scope.dart';
import '../../models/app_error.dart';
import '../../shared/app_icons.dart';
import '../../shared/overlays.dart';
import '../../shared/widgets/empty_state.dart';
import '../../shared/widgets/pages.dart';

/// Loads the stored revision, then shows [ready]. When the stored vaults
/// can't be read, offers to set them aside and start over, unless a later
/// version saved them: then it asks for an update and offers nothing else.
class StartupScreen extends StatefulWidget {
  const StartupScreen({super.key, required this.ready});

  /// What to show once storage is loaded: the shell.
  final Widget ready;

  @override
  State<StartupScreen> createState() => _StartupScreenState();
}

class _StartupScreenState extends State<StartupScreen> {
  late Future<void> _loading = AppScope.appOf(context).init();

  void _retry(Future<void> Function() load) {
    final loading = load();
    setState(() {
      _loading = loading;
    });
  }

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _loading,
    builder: (context, snapshot) {
      if (snapshot.connectionState == ConnectionState.done &&
          !snapshot.hasError) {
        return widget.ready;
      }
      final app = AppScope.appOf(context);
      return AppScaffold(
        body: switch (snapshot.error) {
          null => const Center(child: CircularProgressIndicator()),
          final error when identical(error, AppError.storageDamaged) =>
            _Damaged(onSetAside: () => _retry(app.setAsideStorage)),
          // Only a newer build reads them, so trying again here can't help.
          final error when identical(error, AppError.newerVersion) =>
            EmptyState(
              icon: AppIcon.warning,
              title: 'Bitanon needs an update',
              message: AppError.newerVersion.message,
            ),
          _ => EmptyState(
            icon: AppIcon.warning,
            title: "Bitanon can't reach its storage",
            message:
                'Your vaults are safe. Check that the app has storage '
                'access, then try again.',
            action: FilledButton(
              onPressed: () => _retry(app.init),
              child: const Text('Try again'),
            ),
          ),
        },
      );
    },
  );
}

/// The stored vaults are there but can't be read.
class _Damaged extends StatelessWidget {
  const _Damaged({required this.onSetAside});

  final VoidCallback onSetAside;

  Future<void> _confirm(BuildContext context) async {
    final yes = await confirm(
      context,
      title: 'Set the saved vaults aside?',
      message:
          'Bitanon keeps the unreadable files under a new name and starts '
          'over, so you can restore your vaults from a backup file. Nothing '
          'is deleted.',
      action: 'Set aside and start over',
    );
    if (yes) onSetAside();
  }

  @override
  Widget build(BuildContext context) => EmptyState(
    icon: AppIcon.warning,
    title: "Bitanon can't read its saved vaults",
    message:
        'They may be damaged. Set them aside to start over, then restore '
        'your vaults from a backup file.',
    action: FilledButton(
      onPressed: () => _confirm(context),
      child: const Text('Set aside and start over'),
    ),
  );
}
