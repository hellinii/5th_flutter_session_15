import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    // 발표에서 두 창 나란히 띄우기 좋게 좁은 세로형으로 시작.
    let windowFrame = NSRect(x: 100, y: 100, width: 720, height: 900)
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)

    RegisterGeneratedPlugins(registry: flutterViewController)

    super.awakeFromNib()
  }
}
