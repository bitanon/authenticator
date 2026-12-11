// Pumps the app on a device's screen and saves what it shows, for the store
// screenshots.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:authenticator/app/shell/shell.dart';
import 'package:authenticator/logic/state/app_scope.dart';
import 'package:authenticator/logic/state/shell_state.dart';
import 'package:authenticator/services/time/code_time.dart';
import 'package:authenticator/shared/theme/app_theme.dart';
import 'package:authenticator/shared/theme/material_theme.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../test/support/harness.dart';

/// A screen to capture: its [size] in logical pixels, and how many image
/// pixels each one becomes. Captures go to `brand/captures`,
/// which the brand kit frames.
class Device {
  const Device(this.size, this.pixelRatio, {this.androidBars = true});

  final Size size;
  final double pixelRatio;

  /// Whether Android's status bar and gesture handle frame the app.
  final bool androidBars;
}

/// A Pixel 8, captured at four times its logical size, sharper than the
/// phone itself shows it.
const phone = Device(Size(412, 915), 4);

/// A foldable opened flat, square and on its side (4 by 3), and its outer
/// screen folded (10 by 16): the sizes Google Play asks for.
const unfolded = Device(Size(880, 880), 2.5);
const unfoldedWide = Device(Size(1200, 900), 2.5);
const folded = Device(Size(400, 640), 3);

/// Tablets on their side, 16 by 9: a 7-inch one shows the list and an
/// account side by side, and a 10-inch one the vaults beside them too.
const tablet7 = Device(Size(1024, 576), 3);
const tablet10 = Device(Size(1280, 720), 2.5);

/// A Chromebook window and an Android XR panel, 16 by 9, with no Android
/// bars.
const chromebook = Device(Size(1440, 810), 2, androidBars: false);
const xr = Device(Size(1280, 720), 2.5, androidBars: false);

const _statusBar = 28.0;
const _gestureBar = 20.0;
final _out = Directory('brand/captures');
final _frame = GlobalKey();

/// The device the app was last pumped on.
Device _shown = phone;

/// When the clock row says the time was last checked.
final _checkedAt = DateTime(2026, 3, 1, 8, 57);

/// Loads every font the app bundles, or tests draw boxes for text.
Future<void> loadFonts() async {
  final manifest = await rootBundle.loadString('FontManifest.json');
  for (final family in jsonDecode(manifest) as List<dynamic>) {
    final entry = family as Map<String, dynamic>;
    final loader = FontLoader(entry['family'] as String);
    for (final font in entry['fonts'] as List<dynamic>) {
      final asset = (font as Map<String, dynamic>)['asset'] as String;
      loader.addFont(rootBundle.load(asset));
    }
    await loader.load();
  }
}

/// Shows the app on [device], under its status bar and over its gesture
/// handle.
Future<void> pumpApp(
  WidgetTester tester,
  Harness harness,
  ShellState shell, {
  Device device = phone,
  AppTheme theme = AppTheme.darkTheme,
}) async {
  final bars = device.androidBars
      ? const FakeViewPadding(top: _statusBar, bottom: _gestureBar)
      : FakeViewPadding.zero;
  _shown = device;
  tester.view
    ..physicalSize = device.size
    ..devicePixelRatio = 1
    ..padding = bars
    ..viewPadding = bars;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    AppScope(
      app: harness.app,
      shell: shell,
      child: RepaintBoundary(
        key: _frame,
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Stack(
            children: [
              MaterialApp(
                debugShowCheckedModeBanner: false,
                theme: theme.material,
                home: const Shell(),
              ),
              if (device.androidBars) _SystemBars(ink: theme.text),
            ],
          ),
        ),
      ),
    ),
  );
  await pumpFrames(tester);
}

/// Lets animations finish.
Future<void> pumpFrames(WidgetTester tester) async {
  for (var i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// Sets code time early in a 30-second period, so no code shows as about to
/// change, or in step with the device clock when [inStep]. Either way the
/// clock row reads as after the app's first time check, which tests never
/// make.
Future<void> _setTime(WidgetTester tester, {required bool inStep}) async {
  final into = DateTime.now().millisecondsSinceEpoch % 30000;
  final offset = Duration(milliseconds: inStep ? 0 : 6000 - into);
  CodeTime.adopt(offset, _checkedAt);
  // Lets the app's ticker, on the real clock, show the new codes.
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 1100)),
  );
}

/// Saves what the screen shows as `[name].png`.
Future<void> capture(
  WidgetTester tester,
  String name, {
  bool inStep = false,
}) async {
  await _setTime(tester, inStep: inStep);
  await pumpFrames(tester);
  final boundary =
      _frame.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: _shown.pixelRatio);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    _out.createSync(recursive: true);
    File('${_out.path}/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
  });
}

/// The Android status bar and gesture handle, drawn over the app.
class _SystemBars extends StatelessWidget {
  const _SystemBars({required this.ink});

  final Color ink;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      fontFamily: AppTheme.sans,
      fontSize: 14,
      fontWeight: FontWeight.w500,
      color: ink,
    );
    return Stack(
      children: [
        Positioned(
          top: 0,
          left: 24,
          right: 20,
          height: _statusBar,
          child: Row(
            children: [
              Text('9:30', style: style),
              const Spacer(),
              Icon(Icons.wifi_rounded, size: 16, color: ink),
              const SizedBox(width: 4),
              Icon(Icons.signal_cellular_alt_rounded, size: 16, color: ink),
              const SizedBox(width: 4),
              RotatedBox(
                quarterTurns: 1,
                child: Icon(Icons.battery_full_rounded, size: 18, color: ink),
              ),
            ],
          ),
        ),
        Align(
          alignment: Alignment.bottomCenter,
          child: Container(
            width: 108,
            height: 4,
            margin: const EdgeInsets.only(bottom: 8),
            decoration: BoxDecoration(
              color: ink.withValues(alpha: 0.6),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ),
      ],
    );
  }
}
