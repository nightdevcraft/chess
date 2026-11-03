import AVFoundation
import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // Звуки игры смешиваются с музыкой пользователя, не прерывают и не глушат
    // её и молчат при беззвучном режиме. just_audio сессией не управляет
    // (`handleAudioSessionActivation: false` в feedback.dart).
    try? AVAudioSession.sharedInstance().setCategory(.ambient)
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    // Свои каналы: ссылки, ATT, окно оценки (ChessApple.swift).
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "ChessApple") {
      ChessApple.register(with: registrar)
    }
  }
}
