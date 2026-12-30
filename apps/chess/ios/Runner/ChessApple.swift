import AppTrackingTransparency
import Flutter
import StoreKit
import UIKit

/// Свои каналы к системе, без пакетов (Dart: `lib/core/platform/`):
/// - `chess/links` — открыть адрес: браузер, App Store, почта;
/// - `chess/apple` — разрешение на отслеживание (ATT) и окно оценки.
final class ChessApple: NSObject, FlutterPlugin {
  static func register(with registrar: FlutterPluginRegistrar) {
    let instance = ChessApple()
    let messenger = registrar.messenger()
    registrar.addMethodCallDelegate(
      instance, channel: FlutterMethodChannel(name: "chess/links", binaryMessenger: messenger))
    registrar.addMethodCallDelegate(
      instance, channel: FlutterMethodChannel(name: "chess/apple", binaryMessenger: messenger))
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "openUrl":
      openUrl(call.arguments as? String, result: result)
    case "trackingStatus":
      result(Self.trackingStatus())
    case "requestTracking":
      requestTracking(result: result)
    case "requestReview":
      result(requestReview())
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func openUrl(_ string: String?, result: @escaping FlutterResult) {
    guard let string, let url = URL(string: string) else {
      result(false)
      return
    }
    UIApplication.shared.open(url, options: [:]) { ok in result(ok) }
  }

  // MARK: ATT

  private static func trackingStatus() -> String {
    guard #available(iOS 14, *) else { return "notRequired" }
    return name(ATTrackingManager.trackingAuthorizationStatus)
  }

  @available(iOS 14, *)
  private static func name(_ status: ATTrackingManager.AuthorizationStatus) -> String {
    switch status {
    case .notDetermined: return "notDetermined"
    case .restricted: return "restricted"
    case .denied: return "denied"
    case .authorized: return "authorized"
    @unknown default: return "notDetermined"
    }
  }

  private var trackingResults: [FlutterResult] = []

  private func requestTracking(result: @escaping FlutterResult) {
    guard #available(iOS 14, *) else {
      result("notRequired")
      return
    }
    DispatchQueue.main.async {
      self.requestTrackingWhenActive(result: result)
    }
  }

  @available(iOS 14, *)
  private func requestTrackingWhenActive(result: @escaping FlutterResult) {
    if !trackingResults.isEmpty {
      trackingResults.append(result)
      return
    }
    let status = ATTrackingManager.trackingAuthorizationStatus
    guard status == .notDetermined else {
      result(Self.name(status))
      return
    }
    let app = UIApplication.shared
    guard app.applicationState == .active,
          app.connectedScenes.contains(where: { $0.activationState == .foregroundActive })
    else {
      // Flutter возобновит попытку, когда активируется сцена.
      result(Self.name(status))
      return
    }
    trackingResults.append(result)
    ATTrackingManager.requestTrackingAuthorization { status in
      DispatchQueue.main.async {
        let results = self.trackingResults
        self.trackingResults.removeAll()
        results.forEach { $0(Self.name(status)) }
      }
    }
  }

  // MARK: Оценка

  /// Окно оценки в активной сцене. Покажет ли его система (у неё свой лимит
  /// показов), она не сообщает.
  private func requestReview() -> Bool {
    let scene = UIApplication.shared.connectedScenes
      .first { $0.activationState == .foregroundActive } as? UIWindowScene
    guard let scene else { return false }
    if #available(iOS 16, *) {
      Task { @MainActor in AppStore.requestReview(in: scene) }
    } else {
      SKStoreReviewController.requestReview(in: scene)
    }
    return true
  }
}
