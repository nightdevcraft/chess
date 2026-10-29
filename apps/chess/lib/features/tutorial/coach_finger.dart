import 'dart:math';

import 'package:chess/features/board/board_geometry.dart';
import 'package:chess_engine/chess_engine.dart';
import 'package:flutter/material.dart';

/// Подсказка пальцем в обучении: игрок долго не ходит — полупрозрачный
/// палец стучит по фигуре, которой надо ходить, от неё расходятся волны.
/// [demo] — вторая ступень: палец сам «ведёт» фигуру на нужную клетку.
/// Поверх доски, нажатия не перехватывает.
class CoachFinger extends StatefulWidget {
  const CoachFinger({
    super.key,
    required this.from,
    required this.to,
    required this.viewer,
    required this.accent,
    this.demo = false,
    this.reduceMotion = false,
  });

  final Square from;
  final Square to;
  final Side viewer;
  final Color accent;
  final bool demo;
  final bool reduceMotion;

  @override
  State<CoachFinger> createState() => _CoachFingerState();
}

class _CoachFingerState extends State<CoachFinger> with SingleTickerProviderStateMixin {
  late final AnimationController _t = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400))
    ..repeat();

  @override
  void dispose() {
    _t.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: RepaintBoundary(
      child: CustomPaint(size: Size.infinite, painter: _FingerPainter(widget, _t)),
    ),
  );
}

class _FingerPainter extends CustomPainter {
  _FingerPainter(this.w, this.t) : super(repaint: t);

  final CoachFinger w;
  final Animation<double> t;

  static double _seg(double x, double a, double b) => ((x - a) / (b - a)).clamp(0.0, 1.0);

  @override
  void paint(Canvas canvas, Size size) {
    final g = BoardGeometry(size, viewer: w.viewer);
    final sq = g.sq;
    final a = g.center(w.from);
    final b = g.center(w.to);
    final x = t.value;

    if (w.reduceMotion) {
      // Без движения: только мягко пульсирует клетка фигуры.
      final k = 0.5 + 0.5 * sin(x * pi * 2);
      canvas.drawRect(g.squareRect(w.from), Paint()..color = w.accent.withValues(alpha: 0.18 + 0.22 * k));
      return;
    }

    // Подсветка клетки фигуры — на весь цикл, мягко.
    final fade = 1 - _seg(x, 0.85, 1.0);
    final appear = _seg(x, 0.0, 0.12);
    canvas.drawRect(g.squareRect(w.from), Paint()..color = w.accent.withValues(alpha: 0.22 * appear * fade));

    if (!w.demo) {
      // Два касания: нажатие и волна от фигуры после каждого.
      var press = 0.0;
      for (final at in const [0.18, 0.48]) {
        final p = _seg(x, at, at + 0.08) - _seg(x, at + 0.08, at + 0.16);
        press = max(press, p);
        _ripple(canvas, a, sq, _seg(x, at + 0.06, at + 0.45), fade);
      }
      _finger(canvas, a, sq, press, appear * fade);
      return;
    }

    // Показ хода: нажал на фигуру, повёл на клетку, отпустил.
    final down = _seg(x, 0.12, 0.2);
    final move = Curves.easeInOut.transform(_seg(x, 0.22, 0.68));
    final up = _seg(x, 0.68, 0.76);
    final p = Offset.lerp(a, b, move)!;
    _ripple(canvas, a, sq, _seg(x, 0.16, 0.5), fade);
    _ripple(canvas, b, sq, _seg(x, 0.7, 1.0), fade);
    // След пути — пунктиром, пока палец ведёт.
    if (move > 0) {
      final dash = Paint()
        ..color = w.accent.withValues(alpha: 0.7 * fade)
        ..strokeWidth = sq * 0.06
        ..strokeCap = StrokeCap.round;
      final len = (p - a).distance;
      final dir = len == 0 ? Offset.zero : (p - a) / len;
      for (var d = 0.0; d < len; d += sq * 0.22) {
        canvas.drawLine(a + dir * d, a + dir * min(len, d + sq * 0.1), dash);
      }
    }
    _finger(canvas, p, sq, down - up, appear * fade);
  }

  void _ripple(Canvas canvas, Offset c, double sq, double k, double fade) {
    if (k <= 0 || k >= 1) return;
    for (var i = 0; i < 2; i++) {
      final kk = (k - i * 0.25).clamp(0.0, 1.0);
      if (kk <= 0) continue;
      canvas.drawCircle(
        c,
        sq * (0.3 + 0.9 * kk),
        Paint()
          ..color = w.accent.withValues(alpha: (1 - kk) * 0.9 * fade)
          ..style = PaintingStyle.stroke
          ..strokeWidth = sq * 0.07 * (1 - kk * 0.5),
      );
    }
  }

  /// Палец кончиком в точке [tip]; [press] 0..1 — нажатие (чуть меньше).
  void _finger(Canvas canvas, Offset tip, double sq, double press, double alpha) {
    if (alpha <= 0) return;
    const icon = Icons.touch_app_rounded;
    final s = sq * 1.05 * (1 - 0.1 * press.clamp(0.0, 1.0));
    TextPainter glyph(Color c) => TextPainter(
      text: TextSpan(
        text: String.fromCharCode(icon.codePoint),
        style: TextStyle(fontFamily: icon.fontFamily, package: icon.fontPackage, fontSize: s, color: c),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    // Кончик пальца у значка touch_app — вверху, чуть левее середины.
    final shift = Offset(s * 0.42, s * 0.12);
    final at = tip - shift + Offset(0, sq * 0.08);
    glyph(Colors.black.withValues(alpha: 0.35 * alpha)).paint(canvas, at + Offset(sq * 0.03, sq * 0.05));
    glyph(Colors.white.withValues(alpha: 0.88 * alpha)).paint(canvas, at);
  }

  @override
  bool shouldRepaint(_FingerPainter old) =>
      old.w.from != w.from || old.w.to != w.to || old.w.demo != w.demo || old.w.viewer != w.viewer;
}
