import Cocoa
import FlutterMacOS
import StoreKit

/// Свои каналы к системе, без пакетов (Dart: `lib/core/platform/`):
/// - `chess/links` — открыть адрес: браузер, App Store, почта;
/// - `chess/apple` — окно оценки. ATT на macOS не нужен: «не требуется»;
/// - `chess/menu` — команды строки меню в Dart (`openSettings`).
final class ChessApple: NSObject, FlutterPlugin {
  private weak var viewController: NSViewController?

  /// Канал команд меню: Swift → Dart.
  private static var menuChannel: FlutterMethodChannel?

  /// «Настройки…» из меню приложения.
  static func showSettings() {
    menuChannel?.invokeMethod("openSettings", arguments: nil)
  }

  init(viewController: NSViewController?) {
    self.viewController = viewController
  }

  static func register(with registrar: FlutterPluginRegistrar) {
    register(with: registrar, viewController: nil)
  }

  static func register(with registrar: FlutterPluginRegistrar, viewController: NSViewController?) {
    let instance = ChessApple(viewController: viewController)
    let messenger = registrar.messenger
    registrar.addMethodCallDelegate(
      instance, channel: FlutterMethodChannel(name: "chess/links", binaryMessenger: messenger))
    registrar.addMethodCallDelegate(
      instance, channel: FlutterMethodChannel(name: "chess/apple", binaryMessenger: messenger))
    menuChannel = FlutterMethodChannel(name: "chess/menu", binaryMessenger: messenger)
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "openUrl":
      guard let string = call.arguments as? String, let url = URL(string: string) else {
        result(false)
        return
      }
      result(NSWorkspace.shared.open(url))
    case "trackingStatus", "requestTracking":
      result("notRequired")
    case "requestReview":
      result(requestReview())
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  /// Окно оценки. Покажет ли его система (у неё свой лимит показов), она не
  /// сообщает.
  private func requestReview() -> Bool {
    if #available(macOS 13, *), let viewController {
      Task { @MainActor in AppStore.requestReview(in: viewController) }
    } else {
      SKStoreReviewController.requestReview()
    }
    return true
  }
}
