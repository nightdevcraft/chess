import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)

    RegisterGeneratedPlugins(registry: flutterViewController)

    // Свой канал один: открыть адрес — браузер, магазин, почта.
    let links = FlutterMethodChannel(
      name: "chess/links", binaryMessenger: flutterViewController.engine.binaryMessenger)
    links.setMethodCallHandler { call, result in
      guard call.method == "openUrl" else {
        result(FlutterMethodNotImplemented)
        return
      }
      guard let text = call.arguments as? String, let url = URL(string: text) else {
        result(false)
        return
      }
      result(NSWorkspace.shared.open(url))
    }

    super.awakeFromNib()
  }
}
