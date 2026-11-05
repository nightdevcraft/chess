import 'dart:io';
import 'dart:ui' as ui;

import 'package:chess/app/splash.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../tool/render_splash.dart';

/// Экран запуска iOS и macOS: доска с фигурами на весь экран, aspect fill по
/// центру картинки. Android не трогается.
void main() {
  group('нативные кадры', () {
    test('копии ассета, а не новые рисунки', () {
      final asset = File(kSplashAsset).readAsBytesSync();
      for (final path in splashFrames) {
        final file = File(path);
        expect(file.existsSync(), isTrue, reason: '$path не собран');
        expect(
          listEquals(file.readAsBytesSync(), asset),
          isTrue,
          reason: '$path разошёлся с $kSplashAsset — '
              'пересобрать: flutter test tool/render_splash.dart',
        );
        // Каталог ссылается ровно на этот файл, один, без масштаба: иначе
        // actool молча соберёт набор без картинки.
        final contents = File(
          '${file.parent.path}/Contents.json',
        ).readAsStringSync();
        final name = path.split('/').last;
        expect(
          RegExp(r'"filename"\s*:\s*"([^"]+)"')
              .allMatches(contents)
              .map((m) => m[1])
              .toList(),
          [name],
          reason: '${file.parent.path}/Contents.json',
        );
        expect(contents, isNot(contains('"scale"')), reason: path);
        expect(
          file.parent.listSync().map((f) => f.path.split('/').last).toSet(),
          {'Contents.json', name, if (path.startsWith('ios/')) 'README.md'},
          reason: 'в ${file.parent.path} лишние файлы',
        );
      }
    });

    test('заполнение и фон: storyboard iOS, окно macOS', () {
      expect(kSplashBackground, const Color(0xFF05070F));

      final board = File(
        'ios/Runner/Base.lproj/LaunchScreen.storyboard',
      ).readAsStringSync();
      final bg = RegExp(
        r'<color key="backgroundColor" red="([\d.]+)" green="([\d.]+)" '
        r'blue="([\d.]+)" alpha="1" colorSpace="custom" '
        r'customColorSpace="sRGB"/>',
      ).firstMatch(board)!;
      expect(
        [for (var i = 1; i <= 3; i++) (double.parse(bg[i]!) * 255).round()],
        [0x05, 0x07, 0x0F],
      );
      expect(
        board,
        contains(
          'clipsSubviews="YES" multipleTouchEnabled="YES" '
          'contentMode="scaleAspectFill" image="LaunchImage"',
        ),
      );
      // Ко всем краям вида, не к safe area.
      for (final edge in ['leading', 'trailing', 'top', 'bottom']) {
        expect(
          board,
          contains(
            'firstItem="YRO-k0-Ey4" firstAttribute="$edge" '
            'secondItem="Ze5-6b-2t3" secondAttribute="$edge"',
          ),
          reason: edge,
        );
      }
      expect(board, isNot(contains('safeArea')));

      final mac = File(
        'macos/Runner/MainFlutterWindow.swift',
      ).readAsStringSync();
      expect(
        mac,
        contains(
          'srgbRed: 0x05 / 255.0, green: 0x07 / 255.0, blue: 0x0F / 255.0',
        ),
      );
      expect(mac, contains('contentsGravity = .resizeAspectFill'));
      expect(mac, contains('autoresizingMask = [.width, .height]'));
    });
  });

  testWidgets('BoxFit.cover без полей, центр кадра — центр картинки', (
    tester,
  ) async {
    // Картинка тех же пропорций, что ассет, где цвет пикселя — его
    // координаты: R — x, G — y, B = 255. Фона-заглушки в ней нет нигде.
    final asset = await tester.runAsync(
      () => _decode(File(kSplashAsset).readAsBytesSync()),
    );
    final iw = asset!.width ~/ 8, ih = asset.height ~/ 8;
    final gradient = Uint8List(iw * ih * 4);
    for (var y = 0; y < ih; y++) {
      for (var x = 0; x < iw; x++) {
        final i = (y * iw + x) * 4;
        gradient[i] = (x * 255 / (iw - 1)).round();
        gradient[i + 1] = (y * 255 / (ih - 1)).round();
        gradient[i + 2] = 255;
        gradient[i + 3] = 255;
      }
    }
    final image = (await tester.runAsync(() => _fromPixels(gradient, iw, ih)))!;
    addTearDown(image.dispose);

    const sizes = {
      'iPhone': Size(1206, 2622),
      'iPad портрет': Size(2064, 2752),
      'iPad альбом': Size(2752, 2064),
      'Duo внешний': Size(1398, 2034),
      'Duo внутренний': Size(2853, 2007),
      'Mac': Size(2880, 1800),
    };
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    for (final MapEntry(key: name, value: size) in sizes.entries) {
      tester.view.physicalSize = size;
      final key = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: SplashGate(
            image: image,
            shownFor: Duration.zero,
            child: const ColoredBox(color: Color(0xFFFF0000)),
          ),
        ),
      );
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final frame = (await tester.runAsync(() async {
        final shot = await boundary.toImage();
        final data = await shot.toByteData();
        shot.dispose();
        return data!;
      }))!;
      final w = size.width.toInt(), h = size.height.toInt();
      List<int> at(int x, int y) {
        final i = (y * w + x) * 4;
        return [for (var c = 0; c < 4; c++) frame.getUint8(i + c)];
      }

      // Видимая часть картинки: cover по центру.
      final scale = [w / iw, h / ih].reduce((a, b) => a > b ? a : b);
      final cropW = w / scale, cropH = h / scale;
      final left = (iw - cropW) / 2, top = (ih - cropH) / 2;
      List<int> expected(double fx, double fy) => [
        ((left + fx * cropW) * 255 / (iw - 1)).round(),
        ((top + fy * cropH) * 255 / (ih - 1)).round(),
        255,
        255,
      ];

      for (final (x, y) in [
        (0, 0),
        (w - 1, 0),
        (0, h - 1),
        (w - 1, h - 1),
        (w ~/ 2, 0),
        (w ~/ 2, h - 1),
        (0, h ~/ 2),
        (w - 1, h ~/ 2),
      ]) {
        final px = at(x, y);
        expect(px[2], greaterThan(250), reason: '$name ($x, $y): поле $px');
        final e = expected(x / (w - 1), y / (h - 1));
        expect(px[0], closeTo(e[0], 4), reason: '$name ($x, $y): x $px ≠ $e');
        expect(px[1], closeTo(e[1], 4), reason: '$name ($x, $y): y $px ≠ $e');
      }
      final centre = at(w ~/ 2, h ~/ 2);
      expect(centre[0], closeTo(128, 2), reason: '$name: центр по x $centre');
      expect(centre[1], closeTo(128, 2), reason: '$name: центр по y $centre');
    }
  });

  group('кадр внутри Flutter', () {
    late final ui.Image image;
    setUpAll(() {
      final recorder = ui.PictureRecorder();
      Canvas(recorder);
      image = recorder.endRecording().toImageSync(4, 4);
    });

    test('только iOS и macOS: Android запускается как раньше', () {
      expect(splashShownOn(TargetPlatform.iOS), isTrue);
      expect(splashShownOn(TargetPlatform.macOS), isTrue);
      expect(splashShownOn(TargetPlatform.android), isFalse);
    });

    testWidgets('держится до 400 мс от запуска, растворяется и уходит', (
      tester,
    ) async {
      await tester.pumpWidget(
        SplashGate(
          image: image,
          shownFor: const Duration(milliseconds: 150),
          child: const _Below(),
        ),
      );
      final below = tester.state(find.byType(_Below));
      expect(_opacity(tester), 1);

      // 400 − 150 = 250 мс от первого кадра.
      await tester.pump(const Duration(milliseconds: 249));
      expect(_opacity(tester), 1);
      await tester.pump(const Duration(milliseconds: 2));
      await tester.pump(kSplashFade ~/ 2);
      expect(_opacity(tester), inExclusiveRange(0, 1));

      await tester.pumpAndSettle();
      expect(_opacity(tester), isNull, reason: 'рисунка больше нет');
      expect(
        tester.state(find.byType(_Below)),
        same(below),
        reason: 'приложение под экраном не пересобрано',
      );
    });

    testWidgets('порог пройден до runApp — первый кадр всё равно рисунок', (
      tester,
    ) async {
      await tester.pumpWidget(
        SplashGate(
          image: image,
          shownFor: const Duration(seconds: 1),
          child: const _Below(),
        ),
      );
      expect(_opacity(tester), 1);
      expect(find.byType(CustomPaint), findsWidgets);
      // Уход начинается сразу после первого кадра: за время растворения
      // и пару кадров запаса рисунка уже нет.
      for (var t = 0; t < kSplashFade.inMilliseconds + 50; t += 16) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(_opacity(tester), isNull, reason: 'без задержки сверх порога');
    });
  });
}

class _Below extends StatefulWidget {
  const _Below();

  @override
  State<_Below> createState() => _BelowState();
}

class _BelowState extends State<_Below> {
  @override
  Widget build(BuildContext context) =>
      const ColoredBox(color: Color(0xFF000000));
}

double? _opacity(WidgetTester tester) {
  final fades = tester.widgetList<FadeTransition>(find.byType(FadeTransition));
  return fades.isEmpty ? null : fades.first.opacity.value;
}

Future<ui.Image> _decode(Uint8List bytes) async {
  final codec = await ui.instantiateImageCodec(bytes);
  return (await codec.getNextFrame()).image;
}

Future<ui.Image> _fromPixels(Uint8List rgba, int width, int height) async {
  final buffer = await ui.ImmutableBuffer.fromUint8List(rgba);
  final descriptor = ui.ImageDescriptor.raw(
    buffer,
    width: width,
    height: height,
    pixelFormat: ui.PixelFormat.rgba8888,
  );
  final codec = await descriptor.instantiateCodec();
  return (await codec.getNextFrame()).image;
}
