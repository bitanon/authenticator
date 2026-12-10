import 'package:flutter/foundation.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

/// Reading QR codes from images needs the platform's barcode reader.
bool get readsQrImages =>
    !kIsWeb &&
    switch (defaultTargetPlatform) {
      TargetPlatform.android ||
      TargetPlatform.iOS ||
      TargetPlatform.macOS => true,
      _ => false,
    };

/// Whether QR codes can be scanned here at all: from the camera on the web,
/// and from the camera or an image on Android, iOS and macOS. Windows and
/// Linux have neither.
bool get canScanQr => kIsWeb || readsQrImages;

/// The QR codes in the image at [path], as text.
Future<List<String>> readQrCodes(String path) async {
  final capture = await MobileScannerPlatform.instance.analyzeImage(
    path,
    formats: const [BarcodeFormat.qrCode],
  );
  return [
    for (final barcode in capture?.barcodes ?? const <Barcode>[])
      ?barcode.rawValue,
  ];
}
