import Cocoa
import FlutterMacOS

/// Кадр запуска поверх `FlutterView`: доска с фигурами на всё окно — как
/// `LaunchScreen.storyboard` iOS и первый кадр Flutter (`SplashGate`).
///
/// Launch-экрана у macOS нет как механизма ОС, поэтому стартовый кадр кладёт
/// окно само. Картинка — содержимое слоя с `resizeAspectFill`: заполняет вид
/// без полей при любом размере окна, центр обрезки — центр картинки (доска),
/// как `BoxFit.cover` с `Alignment.center` в Dart. Слой следует за размером
/// вида сам, поэтому ресайз окна на старте картинку не сдвигает.
private final class SplashView: NSView {
  private let image: CGImage?
  private let fill: NSColor

  init(frame: NSRect, image: NSImage?, background: NSColor) {
    // Пиксели, а не NSImage: у aspect fill тогда одна мера — пропорции
    // картинки, без точек и масштаба представлений.
    self.image = image?.cgImage(forProposedRect: nil, context: nil, hints: nil)
    self.fill = background
    super.init(frame: frame)
    wantsLayer = true
    layerContentsRedrawPolicy = .onSetNeedsDisplay
  }

  required init?(coder: NSCoder) { nil }

  override var wantsUpdateLayer: Bool { true }

  override func updateLayer() {
    guard let layer else { return }
    layer.backgroundColor = fill.cgColor
    layer.contents = image
    layer.contentsGravity = .resizeAspectFill
    layer.masksToBounds = true
  }
}

class MainFlutterWindow: NSWindow {
  /// Тёмный край картинки, `kSplashBackground` в Dart. Им же закрашено окно:
  /// до сплеша и под ним белого быть не должно.
  private static let splashBackground = NSColor(
    srgbRed: 0x05 / 255.0, green: 0x07 / 255.0, blue: 0x0F / 255.0, alpha: 1)

  /// Картинка — побайтная копия `assets/splash/splash.jpg`, кладёт
  /// `tool/render_splash.dart`.
  private static let splashArtName = "SplashFrame"

  /// Растворение кадра, когда Flutter нарисовал свой (тот же рисунок).
  private static let splashFadeDuration: TimeInterval = 0.15

  /// Страховка: Dart до сигнала не дошёл — кадр навсегда хуже пустого окна.
  private static let splashTimeout: TimeInterval = 5

  private var windowChannel: FlutterMethodChannel?
  private var splashView: SplashView?
  private var splashTimer: Timer?

  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.backgroundColor = Self.splashBackground
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)
    // Меньше этого партия перестаёт помещаться целиком (эталоны
    // test/golden/goldens/apple/mac_min_*, kMacMinWindow).
    self.contentMinSize = NSSize(width: 390, height: 560)

    // Окно показывается сразу, но с кадром запуска поверх вида Flutter.
    // Снимает его сигнал первого кадра из Dart (`signalMacFirstFrame`).
    addSplashView()
    let timer = Timer(timeInterval: Self.splashTimeout, repeats: false) {
      [weak self] _ in
      self?.dismissSplash()
    }
    // `.common`: модальная панель ОС на старте не должна задержать снятие.
    RunLoop.main.add(timer, forMode: .common)
    splashTimer = timer

    let channel = FlutterMethodChannel(
      name: "chess/window",
      binaryMessenger: flutterViewController.engine.binaryMessenger)
    channel.setMethodCallHandler { [weak self] call, result in
      switch call.method {
      case "didRenderFirstFrame":
        self?.dismissSplash()
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
    windowChannel = channel

    RegisterGeneratedPlugins(registry: flutterViewController)
    // Свои каналы: ссылки, окно оценки, команды меню (ChessApple.swift).
    ChessApple.register(
      with: flutterViewController.registrar(forPlugin: "ChessApple"),
      viewController: flutterViewController)

    super.awakeFromNib()
  }

  deinit {
    splashTimer?.invalidate()
  }

  /// Кадр на всё окно и тянется вместе с ним.
  private func addSplashView() {
    guard let contentView = self.contentView else { return }
    let splash = SplashView(
      frame: contentView.bounds,
      image: NSImage(named: Self.splashArtName),
      background: Self.splashBackground)
    splash.autoresizingMask = [.width, .height]
    contentView.addSubview(splash)
    splashView = splash
  }

  /// Сигнал из Dart и таймаут гонятся между собой: второй вызов ничего не
  /// делает.
  private func dismissSplash() {
    splashTimer?.invalidate()
    splashTimer = nil
    guard let splash = splashView else { return }
    splashView = nil
    NSAnimationContext.runAnimationGroup({ context in
      context.duration = Self.splashFadeDuration
      splash.animator().alphaValue = 0
    }, completionHandler: {
      splash.removeFromSuperview()
    })
  }
}
