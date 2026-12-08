import 'package:authenticator/shared/theme/app_theme.dart';
import 'package:authenticator/shared/widgets/gradient_scaffold.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('screen content clears the navigation bar and keyboard', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(400, 800);
    tester.view.viewPadding = const FakeViewPadding(bottom: 48);
    tester.view.padding = const FakeViewPadding(bottom: 48);
    addTearDown(tester.view.reset);

    const content = Key('content');
    await tester.pumpWidget(
      const MaterialApp(
        home: GradientScaffold(
          theme: AppTheme(),
          child: SizedBox.expand(key: content),
        ),
      ),
    );
    expect(tester.getBottomLeft(find.byKey(content)).dy, 752);

    tester.view.padding = FakeViewPadding.zero;
    tester.view.viewPadding = FakeViewPadding.zero;
    tester.view.systemGestureInsets = const FakeViewPadding(bottom: 32);
    await tester.pump();
    expect(tester.getBottomLeft(find.byKey(content)).dy, 768);

    tester.view.padding = FakeViewPadding.zero;
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pump();
    expect(tester.getBottomLeft(find.byKey(content)).dy, 500);
  });
}
