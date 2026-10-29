import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Спрайты эффектов: белые картинки с альфой из Kenney Particle Pack (CC0),
/// `assets/fx/<имя>.png` 128×128. Цвет задаётся при рисовании
/// ([paintSprite]), так что один спрайт — искры любого цвета.
final class FxSprites {
  const FxSprites(this._images);

  final Map<String, ui.Image> _images;

  ui.Image? operator [](String name) => _images[name];

  static const List<String> names = [
    'star_01', 'star_04', 'star_06', 'star_07', 'star_08', //
    'magic_03', 'magic_05', 'circle_02', 'light_01', 'smoke_04', 'dirt_02',
    'slash_03', 'scratch_01', 'trace_06', 'twirl_01', 'flare_01',
    'crown', // цветная (tools/art: gen.py crown), рисуется без перекраски
  ];
}

Future<FxSprites?> loadFxSprites() async {
  try {
    final images = <String, ui.Image>{};
    for (final n in FxSprites.names) {
      final data = await rootBundle.load('assets/fx/$n.png');
      final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
      images[n] = (await codec.getNextFrame()).image;
    }
    return FxSprites(images);
  } catch (_) {
    return null;
  }
}

/// Спрайты загружаются один раз на всё приложение; пока их нет, эффекты
/// рисуются без спрайтов (только фигуры и затемнение).
final fxSpritesProvider = FutureProvider<FxSprites?>((ref) => loadFxSprites());

/// Спрайт [image] в точке [c] размером [size], цветом [color] с
/// прозрачностью [alpha]. [add] — светящееся сложение цветов (искры, свет);
/// без него — обычное наложение (дым, пыль).
void paintSprite(
  ui.Canvas canvas,
  ui.Image? image,
  ui.Offset c,
  double size,
  ui.Color color, {
  double alpha = 1,
  double angle = 0,
  bool add = true,
}) {
  if (image == null || alpha <= 0 || size <= 0) return;
  final a = (color.a * alpha).clamp(0.0, 1.0);
  final paint = ui.Paint()
    ..colorFilter = ui.ColorFilter.mode(color.withValues(alpha: a), ui.BlendMode.srcIn)
    ..blendMode = add ? ui.BlendMode.plus : ui.BlendMode.srcOver
    ..filterQuality = ui.FilterQuality.medium;
  canvas
    ..save()
    ..translate(c.dx, c.dy)
    ..rotate(angle);
  canvas.drawImageRect(
    image,
    ui.Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
    ui.Rect.fromCenter(center: ui.Offset.zero, width: size, height: size),
    paint,
  );
  canvas.restore();
}
