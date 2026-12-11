import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    self.contentViewController = flutterViewController
    self.title = "Bitanon Authenticator"
    // Opens at 1200 by 800, centred, and never shrinks below what the
    // app's layouts fit.
    self.setContentSize(NSSize(width: 1200, height: 800))
    self.contentMinSize = NSSize(width: 380, height: 600)
    self.center()
    // Codes never show in screenshots, recordings or screen sharing.
    self.sharingType = .none

    RegisterGeneratedPlugins(registry: flutterViewController)
    FlutterMethodChannel(
      name: "dev.bitanon.authenticator/clipboard",
      binaryMessenger: flutterViewController.engine.binaryMessenger
    ).setMethodCallHandler(copySensitive)

    super.awakeFromNib()
  }

  /// Copies a code or setup key for this Mac only, so Universal Clipboard
  /// doesn't hand it to the user's other devices, with the concealed marker
  /// that clipboard managers honour (nspasteboard.org), so they keep it out
  /// of their history.
  private func copySensitive(call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard call.method == "copySensitive" else {
      result(FlutterMethodNotImplemented)
      return
    }
    guard let text = call.arguments as? String else {
      result(FlutterError(code: "invalid_argument", message: "Expected text", details: nil))
      return
    }
    let concealed = NSPasteboard.PasteboardType("org.nspasteboard.ConcealedType")
    let pasteboard = NSPasteboard.general
    _ = pasteboard.prepareForNewContents(with: .currentHostOnly)
    guard pasteboard.setString(text, forType: .string) else {
      result(FlutterError(code: "copy_failed", message: "Clipboard unavailable", details: nil))
      return
    }
    pasteboard.setData(Data(), forType: concealed)
    result(false)
  }
}
