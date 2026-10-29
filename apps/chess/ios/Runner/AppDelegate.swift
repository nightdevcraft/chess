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
    // Свой канал один: открыть адрес — браузер, магазин, почта.
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "ChessLinks") {
      let channel = FlutterMethodChannel(name: "chess/links", binaryMessenger: registrar.messenger())
      channel.setMethodCallHandler { call, result in
        guard call.method == "openUrl" else {
          result(FlutterMethodNotImplemented)
          return
        }
        guard let text = call.arguments as? String, let url = URL(string: text) else {
          result(false)
          return
        }
        UIApplication.shared.open(url) { ok in result(ok) }
      }
    }
  }
}
