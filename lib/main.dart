import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import 'app/app.dart';
import 'features/unlock/data/secure_key_store.dart';
import 'shared/util.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SecureKeyStore.init();
  if (kIsWeb) {
    final scanner = MobileScannerPlatform.instance;
    scanner.setWebBarcodeReader(WebBarcodeReader.zxingJs);
    scanner.setBarcodeLibraryScriptUrl('zxing.js');
  }
  AppTicker.instance; // start the global heartbeat
  runApp(const BitanonApp());
}
