import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)

    RegisterGeneratedPlugins(registry: flutterViewController)
    // Свои каналы: ссылки, окно оценки, команды меню (ChessApple.swift).
    ChessApple.register(
      with: flutterViewController.registrar(forPlugin: "ChessApple"),
      viewController: flutterViewController)

    super.awakeFromNib()
  }
}
