import 'dart:io';

import 'package:chess/app/splash.dart';
import 'package:flutter_test/flutter_test.dart';

/// Картинка экранов запуска iOS и macOS. Запускается руками из `apps/chess`
/// (нужен `sips` — есть в любой macOS):
///
/// ```sh
/// flutter test tool/render_splash.dart
/// ```
///
/// 1. [kSplashSource] (рисунок из `tool/store_art/render.mjs art`,
///    `store/appstore/splash/` → сюда) → [kSplashAsset]:
///    длинная сторона [kSplashLongSide] px, JPEG [kSplashJpegQuality] %.
/// 2. Нативные кадры — побайтные копии [kSplashAsset], ничего не рисуется
///    заново. Один файл без масштаба (Single Scale): `aspectFill` всё равно
///    пересчитывает картинку под экран, а наборы 1x/2x/3x были бы тремя
///    одинаковыми файлами по 340 КБ.
///
/// Android кадра не получает: там окно запуска — своё, как в RuStore.
/// Совпадение копий с ассетом стережёт `test/app/splash_test.dart`.
void main() {
  test('собрать картинку экрана запуска', () async {
    final sips = await Process.run('sips', [
      '-s', 'format', 'jpeg', //
      '-s', 'formatOptions', '$kSplashJpegQuality',
      '-Z', '$kSplashLongSide',
      kSplashSource,
      '--out', kSplashAsset,
    ]);
    expect(sips.exitCode, 0, reason: '${sips.stderr}');
    final bytes = File(kSplashAsset).readAsBytesSync();
    _report(kSplashAsset, bytes.length);
    for (final path in splashFrames) {
      final file = File(path);
      await file.parent.create(recursive: true);
      await file.writeAsBytes(bytes);
      _report(path, bytes.length);
    }
  });
}

/// Исходник: сцена заголовка App Store, перекомпонованная под экран запуска.
const String kSplashSource = '../../docs/apple/splash_chess_2752x1548.png';

/// Длинная сторона ассета: iPad 13" — 2752 px.
const int kSplashLongSide = 2752;

const int kSplashJpegQuality = 90;

/// Нативные кадры — копии [kSplashAsset].
const List<String> splashFrames = [
  'ios/Runner/Assets.xcassets/LaunchImage.imageset/LaunchImage.jpg',
  'macos/Runner/Assets.xcassets/SplashFrame.imageset/SplashFrame.jpg',
];

void _report(String path, int length) {
  // ignore: avoid_print
  print('  $path — $length Б');
}
