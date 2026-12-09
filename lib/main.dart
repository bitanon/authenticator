import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import 'app/app.dart';
import 'shared/util.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  if (kIsWeb) {
    final scanner = MobileScannerPlatform.instance;
    scanner.setWebBarcodeReader(WebBarcodeReader.zxingJs);
    scanner.setBarcodeLibraryScriptUrl('zxing.js');
  }
  AppTicker.instance; // start the global heartbeat
  runApp(const BitanonApp());
}
