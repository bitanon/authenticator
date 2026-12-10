import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "BitanonClipboard") {
      let channel = FlutterMethodChannel(
        name: "dev.bitanon.authenticator/clipboard",
        binaryMessenger: registrar.messenger())
      channel.setMethodCallHandler(copySensitive)
    }
  }

  /// Copies a code or setup key for this device only, so Universal
  /// Clipboard never sends it on, and lets iOS remove it after 30 seconds,
  /// the app's clipboardLifetime. Reading it back would show a paste prompt.
  private func copySensitive(call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard call.method == "copySensitive" else {
      result(FlutterMethodNotImplemented)
      return
    }
    guard let text = call.arguments as? String else {
      result(FlutterError(code: "invalid_argument", message: "Expected text", details: nil))
      return
    }
    UIPasteboard.general.setItems(
      [["public.utf8-plain-text": text]],
      options: [.localOnly: true, .expirationDate: Date().addingTimeInterval(30)])
    result(false)
  }
}
