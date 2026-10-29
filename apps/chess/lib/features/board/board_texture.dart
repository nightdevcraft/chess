import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Сторона картинки текстурной доски при декодировании: доска на планшете
/// с плотностью 2 — около 1400 px, но клетки-материал мельче не видно, а
/// память — 4 байта на пиксель.
const int kBoardTextureDecodeSize = 1024;

/// Картинка текстурной доски 8×8 (`assets/boards/<тема>.webp`, собирает
/// `tools/art/bake_boards.py`): a1 — тёмная внизу слева. `null` — не
/// прочиталась, тогда клетки рисуются цветами темы.
final boardTextureProvider = FutureProvider.family<ui.Image?, String>((ref, asset) async {
  try {
    final data = await rootBundle.load(asset);
    final codec = await ui.instantiateImageCodec(
      data.buffer.asUint8List(),
      targetWidth: kBoardTextureDecodeSize,
      targetHeight: kBoardTextureDecodeSize,
    );
    return (await codec.getNextFrame()).image;
  } catch (_) {
    return null;
  }
});
