import 'dart:math';
import 'dart:ui' as ui;

import 'package:chess/features/board/board_theme.dart';
import 'package:chess/features/board/piece_art.dart';
import 'package:chess_engine/chess_engine.dart';
import 'package:flutter/widgets.dart';
import 'package:path_drawing/path_drawing.dart';

/// Слой силуэта фигуры.
enum _Layer {
  /// Тело: заливка материалом стороны и контур.
  body,

  /// Внешняя линия без заливки (крест короля) — всегда цветом контура.
  outline,

  /// Внутренние линии (пояса, складки) — у тёмных фигур светлые.
  detail,

  /// Мелкие закрашенные детали (глаз коня).
  dot,

  /// Блик гривы — только у тёмного коня.
  sheen,
}

/// Силуэты набора cburnett (Colin M.L. Burnett, GPLv2+; через Lichess) в
/// координатах 45×45. Цвета не из SVG: тело — материал стороны из темы.
const Map<Role, List<(_Layer, String)>> _shapes = {
  Role.king: [
    (_Layer.outline, 'M22.5 11.63V6M20 8h5'),
    (_Layer.body, 'M22.5 25s4.5-7.5 3-10.5c0 0-1-2.5-3-2.5s-3 2.5-3 2.5c-1.5 3 3 10.5 3 10.5'),
    (
      _Layer.body,
      'M11.5 37c5.5 3.5 15.5 3.5 21 0v-7s9-4.5 6-10.5c-4-6.5-13.5-3.5-16 4V27v-3.5c-3.5-7.5-13-10.5-16-4-3 6 5 10 5 10z'
    ),
    (_Layer.detail, 'M11.5 30c5.5-3 15.5-3 21 0m-21 3.5c5.5-3 15.5-3 21 0m-21 3.5c5.5-3 15.5-3 21 0'),
  ],
  Role.queen: [
    (
      _Layer.body,
      'M8 12a2 2 0 1 1-4 0 2 2 0 1 1 4 0m16.5-4.5a2 2 0 1 1-4 0 2 2 0 1 1 4 0M41 12a2 2 0 1 1-4 0 2 2 0 1 1 4 0M16 8.5a2 2 0 1 1-4 0 2 2 0 1 1 4 0M33 9a2 2 0 1 1-4 0 2 2 0 1 1 4 0'
    ),
    (_Layer.body, 'M9 26c8.5-1.5 21-1.5 27 0l2-12-7 11V11l-5.5 13.5-3-15-3 15-5.5-14V25L7 14z'),
    (
      _Layer.body,
      'M9 26c0 2 1.5 2 2.5 4 1 1.5 1 1 .5 3.5-1.5 1-1.5 2.5-1.5 2.5-1.5 1.5.5 2.5.5 2.5 6.5 1 16.5 1 23 0 0 0 1.5-1 0-2.5 0 0 .5-1.5-1-2.5-.5-2.5-.5-2 .5-3.5 1-2 2.5-2 2.5-4-8.5-1.5-18.5-1.5-27 0z'
    ),
    (_Layer.detail, 'M11.5 30c3.5-1 18.5-1 22 0M12 33.5c6-1 15-1 21 0'),
  ],
  Role.rook: [
    (_Layer.body, 'M9 39h27v-3H9zm3-3v-4h21v4zm-1-22V9h4v2h5V9h5v2h5V9h4v5'),
    (_Layer.body, 'M34 14l-3 3H14l-3-3'),
    (_Layer.body, 'M31 17v12.5H14V17'),
    (_Layer.body, 'M31 29.5l1.5 2.5h-20l1.5-2.5'),
    (_Layer.detail, 'M11 14h23'),
  ],
  Role.bishop: [
    (
      _Layer.body,
      'M9 36c3.39-.97 10.11.43 13.5-2 3.39 2.43 10.11 1.03 13.5 2 0 0 1.65.54 3 2-.68.97-1.65.99-3 .5-3.39-.97-10.11.46-13.5-1-3.39 1.46-10.11.03-13.5 1-1.35.49-2.32.47-3-.5 1.35-1.94 3-2 3-2z'
    ),
    (
      _Layer.body,
      'M15 32c2.5 2.5 12.5 2.5 15 0 .5-1.5 0-2 0-2 0-2.5-2.5-4-2.5-4 5.5-1.5 6-11.5-5-15.5-11 4-10.5 14-5 15.5 0 0-2.5 1.5-2.5 4 0 0-.5.5 0 2z'
    ),
    (_Layer.body, 'M25 8a2.5 2.5 0 1 1-5 0 2.5 2.5 0 1 1 5 0z'),
    (_Layer.detail, 'M17.5 26h10M15 30h15m-7.5-14.5v5M20 18h5'),
  ],
  Role.knight: [
    (_Layer.body, 'M22 10c10.5 1 16.5 8 16 29H15c0-9 10-6.5 8-21'),
    (
      _Layer.body,
      'M24 18c.38 2.91-5.55 7.37-8 9-3 2-2.82 4.34-5 4-1.042-.94 1.41-3.04 0-3-1 0 .19 1.23-1 2-1 0-4.003 1-4-4 0-2 6-12 6-12s1.89-1.9 2-3.5c-.73-.994-.5-2-.5-3 1-1 3 2.5 3 2.5h2s.78-1.992 2.5-3c1 0 1 3 1 3'
    ),
    (_Layer.dot, 'M9.5 25.5a.5.5 0 1 1-1 0 .5.5 0 1 1 1 0m5.433-9.75a.5 1.5 30 1 1-.866-.5.5 1.5 30 1 1 .866.5'),
    (
      _Layer.sheen,
      'M24.55 10.4l-.45 1.45.5.15c3.15 1 5.65 2.49 7.9 6.75S35.75 29.06 35.25 39l-.05.5h2.25l.05-.5c.5-10.06-.88-16.85-3.25-21.34s-5.79-6.64-9.19-7.16z'
    ),
  ],
  Role.pawn: [
    (
      _Layer.body,
      'M22.5 9c-2.21 0-4 1.79-4 4 0 .89.29 1.71.78 2.38C17.33 16.5 16 18.59 16 21c0 2.03.94 3.84 2.41 5.03-3 1.06-7.41 5.55-7.41 13.47h23c0-7.92-4.41-12.41-7.41-13.47 1.47-1.19 2.41-3 2.41-5.03 0-2.41-1.33-4.5-3.28-5.62.49-.67.78-1.49.78-2.38 0-2.21-1.79-4-4-4z'
    ),
  ],
};

/// Разобранные пути: разбор SVG дорогой, делаем его один раз.
final Map<Role, List<(_Layer, Path)>> _paths = {};

List<(_Layer, Path)> _pathsOf(Role role) => _paths.putIfAbsent(
      role,
      () => [for (final (layer, d) in _shapes[role]!) (layer, parseSvgPathData(d))],
    );

/// Цвета фигур стороны, взятые из темы: тело — материал фишек Нард.
final class PieceColors {
  const PieceColors({
    required this.body,
    required this.ink,
    required this.detail,
    this.glow,
    this.art,
  });

  /// Из стиля фишек темы. Контур у обеих сторон тёмный — фигура читается на
  /// любой клетке; внутренние линии у тёмных фигур — цветом их канта.
  factory PieceColors.of(BoardTheme theme, Side side) {
    final ink = _darkest(theme.darkChecker.colors);
    final art = theme.pieceArt;
    if (side == Side.white) {
      final s = theme.lightChecker;
      return PieceColors(body: s.colors, ink: ink, detail: ink, glow: s.kind == 'neon' ? s.rim : null, art: art);
    }
    final s = theme.darkChecker;
    // Почти чёрное тело с почти чёрным контуром тонет в тёмной клетке
    // (Ночь, Янтарь, Клён и орех) — такой фигуре контур цветом канта.
    final dark = s.colors.every((c) => c.computeLuminance() < 0.05);
    final outline = dark ? Color.lerp(s.rim, ink, 0.35)! : ink;
    return PieceColors(body: s.colors, ink: outline, detail: s.rim, glow: s.kind == 'neon' ? s.rim : null, art: art);
  }

  /// Армия фигур: есть — фигура рисуется картинкой, цвета выше не нужны.
  final PieceArt? art;

  /// Градиент тела, от светлого края к тёмному.
  final List<Color> body;

  /// Контур.
  final Color ink;

  /// Внутренние линии и мелкие детали.
  final Color detail;

  /// Неоновое свечение вокруг фигуры.
  final Color? glow;

  static Color _darkest(List<Color> cs) {
    final c = cs.reduce((a, b) => a.computeLuminance() <= b.computeLuminance() ? a : b);
    // Совсем чёрный контур на тёмной доске теряется; чуть светлее чёрного.
    return Color.lerp(c, const Color(0xFF000000), 0.35)!;
  }
}

/// Нарисовать фигуру [role] в квадрате [r].
void paintPiece(
  Canvas canvas,
  Rect r,
  Role role,
  Side side,
  PieceColors colors, {
  double opacity = 1,
  bool lifted = false,
}) {
  if (opacity <= 0) return;
  final image = colors.art?.of(side, role);
  if (image != null) {
    _paintImage(canvas, r, image, opacity, lifted, shadow: !colors.art!.hasBusts);
    return;
  }
  final k = r.width / 45;
  canvas.save();
  canvas.translate(r.left, r.top);
  canvas.scale(k);
  final layers = _pathsOf(role);
  // Тень под фигурой: мягкий эллипс у основания.
  canvas.drawOval(
    Rect.fromCenter(center: Offset(23.5, lifted ? 41.5 : 39.8), width: lifted ? 28 : 25, height: lifted ? 6 : 4.5),
    Paint()
      ..color = const Color(0xFF000000).withValues(alpha: (lifted ? 0.32 : 0.22) * opacity)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, lifted ? 2.6 : 1.4),
  );
  final glow = colors.glow;
  if (glow != null) {
    for (final (layer, p) in layers) {
      if (layer != _Layer.body) continue;
      canvas.drawPath(
        p,
        Paint()
          ..color = glow.withValues(alpha: 0.5 * opacity)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.2),
      );
    }
  }
  final bodyColors = colors.body.length > 1 ? colors.body : [colors.body.first, colors.body.first];
  final fill = Paint()
    ..shader = ui.Gradient.linear(
      const Offset(12, 6),
      const Offset(34, 42),
      [for (final c in bodyColors) c.withValues(alpha: c.a * opacity)],
    );
  Paint stroke(Color c) => Paint()
    ..color = c.withValues(alpha: c.a * opacity)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.5
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
  final ink = stroke(colors.ink);
  final detail = stroke(colors.detail);
  for (final (layer, p) in layers) {
    switch (layer) {
      case _Layer.body:
        canvas.drawPath(p, fill);
        canvas.drawPath(p, ink);
      case _Layer.outline:
        canvas.drawPath(p, ink);
      case _Layer.detail:
        canvas.drawPath(p, detail);
      case _Layer.dot:
        canvas.drawPath(p, Paint()..color = colors.detail.withValues(alpha: opacity));
        canvas.drawPath(p, detail);
      case _Layer.sheen:
        if (side == Side.black) {
          canvas.drawPath(p, Paint()..color = colors.detail.withValues(alpha: 0.55 * opacity));
        }
    }
  }
  canvas.restore();
}

/// Фигуры для подписей и превью: значок фигуры как виджет.
class PieceIcon extends StatelessWidget {
  const PieceIcon({super.key, required this.role, required this.side, required this.theme, this.size = 32});

  final Role role;
  final Side side;
  final BoardTheme theme;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: size,
        child: CustomPaint(painter: _PieceIconPainter(role, side, theme)),
      );
}

class _PieceIconPainter extends CustomPainter {
  _PieceIconPainter(this.role, this.side, this.theme);

  final Role role;
  final Side side;
  final BoardTheme theme;

  @override
  void paint(Canvas canvas, Size size) {
    final d = min(size.width, size.height);
    paintPiece(
      canvas,
      Rect.fromCenter(center: size.center(Offset.zero), width: d, height: d),
      role,
      side,
      PieceColors.of(theme, side),
    );
  }

  @override
  bool shouldRepaint(_PieceIconPainter old) => old.role != role || old.side != side || old.theme != theme;
}

/// Фигура армии — картинкой. Картинка квадратная, фигура стоит на её нижней
/// кромке; тень — тот же эллипс, что у классических фигур.
void _paintImage(Canvas canvas, Rect r, ui.Image image, double opacity, bool lifted, {bool shadow = true}) {
  final w = r.width;
  if (shadow) {
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(r.center.dx, r.top + w * (lifted ? 0.93 : 0.9)),
        width: w * (lifted ? 0.6 : 0.52),
        height: w * (lifted ? 0.13 : 0.09),
      ),
      Paint()
        ..color = const Color(0xFF000000).withValues(alpha: (lifted ? 0.32 : 0.22) * opacity)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, w * (lifted ? 0.05 : 0.03)),
    );
  }
  final src = Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble());
  // Картинка чуть больше клетки, как и классическая фигура: у той поля по краям.
  final dst = Rect.fromCenter(center: r.center.translate(0, -w * 0.02), width: w * 1.02, height: w * 1.02);
  canvas.drawImageRect(
    image,
    src,
    dst,
    Paint()
      ..filterQuality = FilterQuality.medium
      ..color = Color.fromRGBO(0, 0, 0, opacity),
  );
}
