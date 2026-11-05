import 'dart:math';

import 'package:chess/core/settings/core_settings.dart';
import 'package:chess/features/board/board_theme.dart';
import 'package:chess/features/board/fx_sprites.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Фон экрана у тем наборов: картинка чуть проступает сквозь цвет фона,
/// края уходят в цвет, поверх — медленный живой слой (пылинки или листья
/// со светлячками). У обычных тем — просто [child].
class Backdrop extends ConsumerWidget {
  const Backdrop({super.key, required this.child});

  final Widget child;

  /// Насколько видна картинка фона.
  static const double opacity = 0.42;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = BoardThemeScope.of(context);
    final image = t.backdrop;
    if (image == null) return child;
    final reduce = ref.watch(coreSettingsProvider.select((s) => s.reduceMotion)) ||
        (MediaQuery.maybeDisableAnimationsOf(context) ?? false);
    final fx = t.backdropFx;
    return Stack(
      fit: StackFit.expand,
      children: [
        ColoredBox(color: t.background),
        Opacity(
          opacity: opacity,
          child: Image.asset(image, fit: BoxFit.cover, gaplessPlayback: true, excludeFromSemantics: true),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              radius: 0.95,
              colors: [t.background.withValues(alpha: 0), t.background.withValues(alpha: 0.85)],
              stops: const [0.45, 1],
            ),
          ),
        ),
        if (!reduce && fx != null) IgnorePointer(child: RepaintBoundary(child: _Ambient(kind: fx, sprites: t.fx))),
        child,
      ],
    );
  }
}

class _Ambient extends StatefulWidget {
  const _Ambient({required this.kind, required this.sprites});

  final String kind;
  final FxSprites? sprites;

  @override
  State<_Ambient> createState() => _AmbientState();
}

class _AmbientState extends State<_Ambient> with TickerProviderStateMixin {
  /// Время частиц идёт без сброса: кадр — функция времени, и у функции нет
  /// «конца круга», на котором всё прыгало бы на исходные места (раньше —
  /// каждые 60 секунд). Время — от тикера, поэтому в тестах оно подставное
  /// и кадры эталонов прежние.
  late final AnimationController _time = AnimationController.unbounded(vsync: this);
  late final Ticker _ticker =
      createTicker((elapsed) => _time.value = elapsed.inMicroseconds / Duration.microsecondsPerSecond);

  @override
  void initState() {
    super.initState();
    _ticker.start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(
        size: Size.infinite,
        painter: AmbientPainter(widget.kind, widget.sprites, _time),
      );
}

/// Живой слой фона. [time] — секунды от старта, без сброса; кадр — функция
/// времени.
class AmbientPainter extends CustomPainter {
  AmbientPainter(this.kind, this.sprites, this.time) : super(repaint: time);

  final String kind;
  final FxSprites? sprites;
  final Animation<double> time;

  /// Доля пути у края, на которой частица проявляется и гаснет.
  static const double _edge = 0.12;

  /// Частица проходит путь чуть длиннее экрана ([u] от 0 до 1) и у обоих
  /// концов пути гаснет: переход с конца на начало не виден.
  static double _fade(double u) {
    final e = (min(u, 1 - u) / _edge).clamp(0.0, 1.0);
    return e * e * (3 - 2 * e);
  }

  @override
  void paint(Canvas canvas, Size size) => paintAt(canvas, size, time.value);

  void paintAt(Canvas canvas, Size size, double time) {
    switch (kind) {
      case 'dust':
        _dust(canvas, size, time);
      case 'leaves':
        _leaves(canvas, size, time);
    }
  }

  /// Тёплые пылинки медленно поднимаются в лучах и мерцают.
  void _dust(Canvas canvas, Size s, double time) {
    final rnd = Random(3);
    for (var i = 0; i < 34; i++) {
      final x0 = rnd.nextDouble();
      final y0 = rnd.nextDouble();
      final speed = 0.006 + rnd.nextDouble() * 0.014;
      final phase = rnd.nextDouble() * pi * 2;
      final r = 1.5 + rnd.nextDouble() * 3;
      final u = (y0 - time * speed) % 1.0;
      final y = u * 1.1 - 0.05;
      final x = x0 + sin(time * 0.3 + phase) * 0.02;
      final tw = 0.45 + 0.55 * sin(time * 1.3 + phase).abs();
      final c = Offset(x * s.width, y * s.height);
      _glow(canvas, c, r * 4, const Color(0xFFFFE2A0), 0.55 * tw * _fade(u));
    }
  }

  /// Листья падают и кружатся; между стволами мигают светлячки.
  void _leaves(Canvas canvas, Size s, double time) {
    final rnd = Random(7);
    for (var i = 0; i < 14; i++) {
      final x0 = rnd.nextDouble();
      final y0 = rnd.nextDouble();
      final speed = 0.012 + rnd.nextDouble() * 0.018;
      final phase = rnd.nextDouble() * pi * 2;
      final len = 6 + rnd.nextDouble() * 6;
      final u = (y0 + time * speed) % 1.0;
      final y = u * 1.1 - 0.05;
      final fade = _fade(u);
      final x = x0 + sin(time * 0.5 + phase) * 0.04;
      final angle = sin(time * 0.8 + phase) * 1.2 + phase;
      canvas
        ..save()
        ..translate(x * s.width, y * s.height)
        ..rotate(angle);
      final leaf = Path()
        ..moveTo(-len, 0)
        ..quadraticBezierTo(0, -len * 0.55, len, 0)
        ..quadraticBezierTo(0, len * 0.55, -len, 0)
        ..close();
      canvas.drawPath(leaf, Paint()..color = (i.isEven ? const Color(0xFF7FAE5A) : const Color(0xFFA9B865)).withValues(alpha: 0.5 * fade));
      canvas.drawLine(
        Offset(-len, 0),
        Offset(len, 0),
        Paint()
          ..color = const Color(0xFF3F6A32).withValues(alpha: 0.5 * fade)
          ..strokeWidth = 0.8,
      );
      canvas.restore();
    }
    for (var i = 0; i < 12; i++) {
      final x0 = rnd.nextDouble();
      final y0 = 0.15 + rnd.nextDouble() * 0.8;
      final phase = rnd.nextDouble() * pi * 2;
      final x = x0 + sin(time * 0.21 + phase) * 0.05;
      final y = y0 + cos(time * 0.17 + phase) * 0.04;
      final a = max(0.0, sin(time * 0.9 + phase));
      _glow(canvas, Offset(x * s.width, y * s.height), 14, const Color(0xFFE6FF96), 0.9 * a);
    }
  }

  void _glow(Canvas canvas, Offset c, double size, Color color, double alpha) {
    final img = sprites?['light_01'];
    if (img != null) {
      paintSprite(canvas, img, c, size * 2, color, alpha: alpha);
      return;
    }
    canvas.drawCircle(
      c,
      size * 0.35,
      Paint()
        ..color = color.withValues(alpha: alpha * 0.6)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, size * 0.3),
    );
  }

  @override
  bool shouldRepaint(AmbientPainter old) => old.kind != kind || old.sprites != sprites || old.time != time;
}
