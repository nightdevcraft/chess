import 'dart:ui' as ui;

import 'package:chess/features/board/board_theme.dart';
import 'package:chess/features/progress/styles_catalog.dart';
import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';

/// Карточка для «Поделиться»: стикер на фоне темы, подпись и название игры.
///
/// Прозрачный WEBP мессенджеры показывают по-разному: Telegram, например,
/// превращает его в картинку на чёрном фоне. Поэтому делимся готовой
/// PNG-карточкой, а настоящие стикеры — через пак в Telegram.
Future<Uint8List> renderStickerCard({
  required CollectionItem item,
  required BoardTheme theme,
  required String caption,
  required String footer,
}) async {
  const size = 1080.0;
  final data = await rootBundle.load(stickerAsset(item));
  final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
  final ui.Image sticker;
  try {
    sticker = (await codec.getNextFrame()).image;
  } finally {
    codec.dispose();
  }

  final rec = ui.PictureRecorder();
  final c = Canvas(rec);
  const rect = Rect.fromLTWH(0, 0, size, size);
  c.drawRect(
    rect,
    Paint()..shader = ui.Gradient.linear(rect.topCenter, rect.bottomCenter, [theme.surface, theme.background]),
  );
  // Мягкое пятно акцента за персонажем.
  c.drawCircle(
    const Offset(size / 2, 440),
    330,
    Paint()
      ..color = theme.accent.withValues(alpha: 0.16)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 60),
  );
  const side = 720.0;
  c.drawImageRect(
    sticker,
    Rect.fromLTWH(0, 0, sticker.width.toDouble(), sticker.height.toDouble()),
    const Rect.fromLTWH((size - side) / 2, 80, side, side),
    Paint()..filterQuality = FilterQuality.high,
  );

  final painters = <TextPainter>[];
  void text(String s, double y, double fontSize, Color color, FontWeight weight) {
    final tp = TextPainter(
      text: TextSpan(
        text: s,
        style: TextStyle(fontFamily: 'Onest', fontSize: fontSize, color: color, fontWeight: weight),
      ),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
      maxLines: 2,
      ellipsis: '…',
    )..layout(maxWidth: size - 120);
    tp.paint(c, Offset((size - tp.width) / 2, y));
    painters.add(tp);
  }

  text(caption, 830, 64, theme.text, FontWeight.w800);
  text(footer, 978, 34, theme.textMuted, FontWeight.w600);

  // Картинки и раскладки текста держат память движка — отдаём сразу, не
  // дожидаясь сборщика мусора (карточка 1080×1080 — это 4.6 МБ).
  final picture = rec.endRecording();
  sticker.dispose();
  for (final tp in painters) {
    tp.dispose();
  }
  final image = await picture.toImage(size.toInt(), size.toInt());
  picture.dispose();
  try {
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    return png!.buffer.asUint8List();
  } finally {
    image.dispose();
  }
}
