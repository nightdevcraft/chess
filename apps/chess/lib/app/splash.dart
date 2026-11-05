import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Экран запуска iOS и macOS: доска с фигурами на весь экран.
///
/// Картинка одна на все экраны запуска: [kSplashAsset] — JPEG из
/// `docs/apple/splash_chess_2752x1548.png` (сцена заголовка App Store,
/// перекомпонованная: доска меньше и строго в центре — `tool/store_art/`).
/// Нативные кадры iOS (`LaunchImage`) и macOS (`SplashFrame`) — побайтные
/// копии этого файла, их кладёт `tool/render_splash.dart`; совпадение стережёт
/// `test/app/splash_test.dart`.
///
/// Везде одно заполнение — aspect fill по центру картинки (доска в центре и
/// видна целиком при любой обрезке: на iPhone в портрете остаётся средняя
/// четверть ширины, доска уже неё):
/// `scaleAspectFill` в storyboard, `resizeAspectFill` у слоя окна macOS и
/// [BoxFit.cover] с [Alignment.center] здесь. Полей не бывает ни при каком
/// размере экрана, а края обрезаются одинаково, и переход незаметен.
///
/// Android не участвует: там окно запуска — своё, как в RuStore.

/// Тёмный цвет края картинки. Им закрашены `LaunchScreen.storyboard` и окно
/// macOS: если при повороте кадр на миг не покрыл экран, мелькнёт тот же цвет.
const Color kSplashBackground = Color(0xFF05070F);

/// Картинка экрана запуска: 2752×1548, JPEG 90. Длинной стороны хватает на
/// iPad 13" и Retina Mac; больше не брать — тяжёлый экран запуска iOS может
/// не показать (останется однотонный фон).
const String kSplashAsset = 'assets/splash/splash.jpg';

/// Платформы со статичным нативным кадром. На Android Flutter экрана запуска
/// не рисует: системный экран Android 12+ (круг с фоном иконки, 240 dp) не
/// совпадает с этим рисунком, и стык был бы виден.
bool splashShownOn(TargetPlatform platform) =>
    platform == TargetPlatform.iOS || platform == TargetPlatform.macOS;

/// Сколько рисунок обязан простоять на экране, прежде чем уйти: картинка,
/// мелькнувшая на 150 мс, читается как сбой отрисовки. Считается от входа в
/// `main` — нативный кадр к этому моменту уже на экране, а всё, что `main`
/// ждёт до `runApp`, идёт под ним. Сверх этого ничего не ждём.
const Duration kSplashMinimum = Duration(milliseconds: 400);

/// Растворение экрана запуска внутри Flutter.
const Duration kSplashFade = Duration(milliseconds: 280);

/// Картинка для экрана запуска; `null` — на этой платформе его нет. Грузится
/// до `runApp`: первый кадр Flutter обязан совпасть с нативным сразу, без
/// пустого кадра на время декодирования.
Future<ui.Image?> loadSplashImage(AssetBundle bundle) async {
  try {
    final data = await bundle.load(kSplashAsset);
    final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
    return (await codec.getNextFrame()).image;
  } catch (e) {
    debugPrint('Экран запуска: $e');
    return null;
  }
}

/// Рисует кадр экрана запуска: фон и картинку в [BoxFit.cover] по центру —
/// как `scaleAspectFill` iOS и `resizeAspectFill` macOS.
class SplashPainter extends CustomPainter {
  const SplashPainter({required this.image});

  final ui.Image image;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(rect, Paint()..color = kSplashBackground);
    paintImage(
      canvas: canvas,
      rect: rect,
      image: image,
      fit: BoxFit.cover,
      alignment: Alignment.center,
      filterQuality: FilterQuality.medium,
    );
  }

  @override
  bool shouldRepaint(SplashPainter old) => old.image != image;
}

/// Экран запуска поверх приложения — тот же кадр, что нативный. Стоит до
/// [kSplashMinimum] от входа в `main` ([shownFor] — сколько уже прошло) и
/// растворяется за [kSplashFade]. Приложение под ним строится сразу.
///
/// Уйдя, убирает рисунок из дерева, а обёртку оставляет: смена места `child`
/// пересобрала бы приложение с нуля.
class SplashGate extends StatefulWidget {
  const SplashGate({
    super.key,
    required this.image,
    required this.shownFor,
    required this.child,
  });

  final ui.Image image;
  final Duration shownFor;
  final Widget child;

  @override
  State<SplashGate> createState() => _SplashGateState();
}

class _SplashGateState extends State<SplashGate>
    with SingleTickerProviderStateMixin {
  late final AnimationController _fade = AnimationController(
    vsync: this,
    duration: kSplashFade,
    value: 1,
  );
  Timer? _hold;
  bool _gone = false;

  @override
  void initState() {
    super.initState();
    final left = kSplashMinimum - widget.shownFor;
    // Первый кадр — всегда рисунок целиком, даже если порог уже пройден.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _hold = Timer(left.isNegative ? Duration.zero : left, _dismiss);
    });
  }

  @override
  void dispose() {
    _hold?.cancel();
    _fade.dispose();
    super.dispose();
  }

  Future<void> _dismiss() async {
    await _fade.reverse();
    if (mounted) setState(() => _gone = true);
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Stack(
        fit: StackFit.expand,
        children: [
          widget.child,
          if (!_gone)
            IgnorePointer(
              child: FadeTransition(
                opacity: _fade,
                child: CustomPaint(
                  size: Size.infinite,
                  painter: SplashPainter(image: widget.image),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Канал окна macOS (`MainFlutterWindow.swift`). Поверх вида Flutter там лежит
/// нативный кадр запуска; по этому сигналу он растворяется за 0,15 с.
const MethodChannel _macWindow = MethodChannel('chess/window');

/// Сообщить окну macOS, что первый кадр Flutter нарисован. На других
/// платформах ничего не делает. Не дошёл сигнал — окно снимет кадр само
/// через 5 с.
void signalMacFirstFrame() {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.macOS) return;
  WidgetsBinding.instance.addPostFrameCallback((_) async {
    try {
      await _macWindow.invokeMethod<void>('didRenderFirstFrame');
    } on PlatformException {
      // Снять кадр есть кому и без нас — страховочный таймер окна.
    } on MissingPluginException {
      // Тесты и раннеры без нативной стороны.
    }
  });
}
