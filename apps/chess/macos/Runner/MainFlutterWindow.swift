import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)
    // Меньше этого партия перестаёт помещаться целиком (эталоны
    // test/golden/goldens/apple/mac_min_*, kMacMinWindow).
    self.contentMinSize = NSSize(width: 390, height: 560)

    RegisterGeneratedPlugins(registry: flutterViewController)
    // Свои каналы: ссылки, окно оценки, команды меню (ChessApple.swift).
    ChessApple.register(
      with: flutterViewController.registrar(forPlugin: "ChessApple"),
      viewController: flutterViewController)

    super.awakeFromNib()
  }
}
