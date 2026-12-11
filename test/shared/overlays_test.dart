import 'dart:async';

import 'package:authenticator/shared/overlays.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/widget_harness.dart';

void main() {
  startHeartbeat();

  Future<Future<bool>> askToEmpty(WidgetTester tester, Size size) async {
    final harness = await loadHarness(tester);
    late BuildContext context;
    await pumpScreen(
      tester,
      Builder(
        builder: (inner) {
          context = inner;
          return const Scaffold();
        },
      ),
      harness: harness,
      size: size,
    );
    final answer = confirm(
      context,
      title: 'Delete all forever?',
      message: "These accounts can't be recovered.",
      action: 'Delete all forever',
      destructive: true,
    );
    await tester.pumpAndSettle();
    return answer;
  }

  testWidgets('a prompt is a bottom sheet on a phone', (tester) async {
    final answer = await askToEmpty(tester, phone);
    expect(find.byType(BottomSheet), findsOneWidget);
    expect(find.byType(Dialog), findsNothing);
    await tester.tap(find.text('Delete all forever'));
    await tester.pumpAndSettle();
    expect(await answer, isTrue);
  });

  testWidgets('a prompt is a dialog on a wide screen', (tester) async {
    final answer = await askToEmpty(tester, desktop);
    expect(find.byType(Dialog), findsOneWidget);
    expect(find.byType(BottomSheet), findsNothing);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(await answer, isFalse);
  });

  testWidgets('a confirmation names its action, never OK or Yes', (
    tester,
  ) async {
    await askToEmpty(tester, phone);
    expect(
      find.widgetWithText(FilledButton, 'Delete all forever'),
      findsOneWidget,
    );
    expect(find.text('OK'), findsNothing);
    expect(find.text('Yes'), findsNothing);
  });

  testWidgets('a sheet opens on the app navigator, so a lock closes it', (
    tester,
  ) async {
    final harness = await loadHarness(tester);
    final inner = GlobalKey<NavigatorState>();
    late BuildContext context;
    await pumpScreen(
      tester,
      Navigator(
        key: inner,
        onGenerateRoute: (_) => MaterialPageRoute<void>(
          builder: (page) {
            context = page;
            return const Scaffold();
          },
        ),
      ),
      harness: harness,
    );
    unawaited(
      showAdaptive<void>(
        context,
        title: 'Create vault',
        builder: (_) => const SizedBox(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(inner),
        matching: find.byType(BottomSheet),
      ),
      findsNothing,
    );
  });
}
