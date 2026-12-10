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

    super.awakeFromNib()
  }
}
