import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame

    // The Flutter view is black unless cleared, which hides the desktop.
    isOpaque = false
    backgroundColor = .clear
    titlebarAppearsTransparent = true
    flutterViewController.backgroundColor = .clear

    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)

    if let content = contentView {
      let effect = NSVisualEffectView(frame: content.bounds)
      effect.material = .underWindowBackground
      effect.blendingMode = .behindWindow
      effect.state = .active
      effect.autoresizingMask = [.width, .height]
      content.addSubview(
        effect,
        positioned: .below,
        relativeTo: flutterViewController.view
      )
    }

    RegisterGeneratedPlugins(registry: flutterViewController)

    super.awakeFromNib()
  }
}
