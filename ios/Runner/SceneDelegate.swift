import Flutter
import UIKit

/// Covers the app while it is inactive, so the app switcher's snapshot
/// never shows codes. The cover goes up before iOS takes the snapshot,
/// sooner than Flutter could draw one.
class SceneDelegate: FlutterSceneDelegate {
  private var cover: UIView?

  override init() {
    super.init()
    let center = NotificationCenter.default
    center.addObserver(
      self, selector: #selector(showCover(_:)),
      name: UIScene.willDeactivateNotification, object: nil)
    center.addObserver(
      self, selector: #selector(hideCover(_:)),
      name: UIScene.didActivateNotification, object: nil)
  }

  @objc private func showCover(_ note: Notification) {
    guard cover == nil, let window = window,
      (note.object as? UIScene) === window.windowScene
    else { return }
    let view = UIView(frame: window.bounds)
    view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    view.backgroundColor = UIColor(named: "LaunchBackground") ?? .black
    window.addSubview(view)
    cover = view
  }

  @objc private func hideCover(_ note: Notification) {
    guard (note.object as? UIScene) === window?.windowScene else { return }
    cover?.removeFromSuperview()
    cover = nil
  }
}
