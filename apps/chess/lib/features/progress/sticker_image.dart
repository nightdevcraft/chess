import 'dart:math';

import 'package:chess/features/progress/styles_catalog.dart';
import 'package:flutter/widgets.dart';

/// Картинка стикера, декодированная под свой размер на экране: исходник
/// 512×512, а в сетке и тостах он в разы меньше — без этого каждый стикер
/// занимал бы в памяти целый мегабайт.
class StickerImage extends StatelessWidget {
  const StickerImage(this.item, {super.key, this.fit = BoxFit.contain, this.color, this.colorBlendMode});

  final CollectionItem item;
  final BoxFit fit;
  final Color? color;
  final BlendMode? colorBlendMode;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      final dpr = MediaQuery.maybeDevicePixelRatioOf(context) ?? 2;
      final side = min(c.maxWidth, c.maxHeight);
      final px = side.isFinite ? (side * dpr).ceil().clamp(48, 512) : 512;
      return Image.asset(
        stickerAsset(item),
        fit: fit,
        cacheWidth: px,
        color: color,
        colorBlendMode: colorBlendMode,
        // Картинки ещё нет (сезонный стикер ждёт отрисовки) — пустое
        // место, а не красный квадрат ошибки.
        errorBuilder: (_, _, _) => const SizedBox.shrink(),
      );
    },
  );
}
