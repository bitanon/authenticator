import 'dart:convert';
import 'dart:io';

import 'package:authenticator/app/shell/shell.dart';
import 'package:authenticator/logic/state/app_controller.dart';
import 'package:authenticator/logic/state/app_scope.dart';
import 'package:authenticator/logic/state/shell_state.dart';
import 'package:authenticator/models/app_error.dart';
import 'package:authenticator/screens/startup/startup_screen.dart';
import 'package:authenticator/shared/theme/app_theme.dart';
import 'package:authenticator/shared/theme/material_theme.dart';
import 'package:authenticator/vault/storage/vault_revision.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/harness.dart';
import '../../support/widget_harness.dart';

void main() {
  startHeartbeat();

  testWidgets('damaged storage can be set aside to start over', (
    tester,
  ) async {
    final directory = (await tester.runAsync(
      () => Directory.systemTemp.createTemp('bitanon-test-'),
    ))!;
    await tester.runAsync(() async {
      for (final name in ['vaults.json', 'vaults.copy.json']) {
        await File('${directory.path}/$name').writeAsString('{"revision":');
      }
    });
    final app = AppController(
      repository: VaultRepository(directory: directory),
      keys: MemoryKeyStore(),
    );
    final shell = ShellState();
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox());
      shell.dispose();
      app.dispose();
      await tester.runAsync(() => directory.delete(recursive: true));
    });

    await tester.pumpWidget(
      AppScope(
        app: app,
        shell: shell,
        child: MaterialApp(
          theme: AppTheme.darkTheme.material,
          home: const StartupScreen(ready: Shell()),
        ),
      ),
    );
    await _settle(tester);
    expect(find.text("Bitanon can't read its saved vaults"), findsOneWidget);

    await tester.tap(find.text('Set aside and start over'));
    await _settle(tester);
    // The prompt's button, above the screen's own.
    await tester.tap(
      find.widgetWithText(FilledButton, 'Set aside and start over').last,
    );
    await _settle(tester);
    expect(find.widgetWithText(FilledButton, 'Set passphrase'), findsOneWidget);
    final kept = (await tester.runAsync(
      () => directory.list().map((file) => file.uri.pathSegments.last).toList(),
    ))!;
    expect(kept.where((name) => name.startsWith('unreadable-')), hasLength(2));
  });

  testWidgets('a later version asks for an update and sets nothing aside', (
    tester,
  ) async {
    final harness = await loadHarness(tester);
    final directory = harness.directory;
    await tester.runAsync(() async {
      for (final name in ['vaults.json', 'vaults.copy.json']) {
        await File(
          '${directory.path}/$name',
        ).writeAsString(jsonEncode({'version': 2, 'revision': 1}));
      }
    });
    await pumpScreen(
      tester,
      const StartupScreen(ready: Shell()),
      harness: harness,
    );
    await _settle(tester);
    expect(find.text('Bitanon needs an update'), findsOneWidget);
    expect(find.text(AppError.newerVersion.message), findsOneWidget);
    expect(find.text('Set aside and start over'), findsNothing);
    expect(find.byType(FilledButton), findsNothing);
    final kept = (await tester.runAsync(
      () => directory.list().map((file) => file.uri.pathSegments.last).toList(),
    ))!;
    expect(kept.where((name) => name.startsWith('unreadable-')), isEmpty);
  });
}

/// Lets storage work on the real clock, then the widgets catch up.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 40; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump(const Duration(milliseconds: 100));
  }
}
