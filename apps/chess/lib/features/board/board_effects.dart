import 'dart:math';

import 'package:chess/features/board/board_theme.dart';
import 'package:chess/features/board/fx_sprites.dart';
import 'package:chess/features/board/piece_shapes.dart';
import 'package:chess_engine/chess_engine.dart';
import 'package:flutter/widgets.dart';

/// Эффекты из коллекции: след летящей фишки и праздник победы. Рисуются и на
/// доске, и в превью «Коллекции» — поэтому отдельно от художника доски.
///
/// Всё детерминировано: частицы берутся из `Random` с постоянным зерном, а
/// положение — функция времени. Один и тот же кадр всегда одинаков
/// (голдены, повторы).
abstract final class BoardEffects {
  // ------------------------------------------------------------ след хода

  /// След, при котором фигура не летит, а исчезает и проявляется.
  static bool teleports(String kind) => kind == 'magic' || kind == 'lightning';

  /// Прозрачность фигуры в начале (`atStart`) и в конце пути: «Магия»
  /// плавно тает и проявляется, «Молния» переносит фигуру вспышкой.
  static double teleportOpacity(double t, {required bool atStart, String kind = 'magic'}) => kind == 'lightning'
      ? (atStart ? 1 - ((t - 0.3) / 0.12).clamp(0.0, 1.0) : ((t - 0.42) / 0.13).clamp(0.0, 1.0))
      : (atStart ? (1 - t / 0.45).clamp(0.0, 1.0) : ((t - 0.4) / 0.5).clamp(0.0, 1.0));

  /// След за фишкой, летящей по кривой [at] (0..1); [t] — где она сейчас,
  /// [r] — радиус фишки. [piece] рисует саму фигуру с центром в точке —
  /// для «Тени» (силуэты); без него тени — простые пятна.
  static void paintTrail(
    Canvas canvas,
    Offset Function(double) at,
    double t,
    String kind,
    BoardTheme theme,
    double r, {
    void Function(Offset center)? piece,
  }) {
    if (kind == 'none' || t <= 0.02) return;
    switch (kind) {
      case 'stardust':
        // Искры осыпаются за фигурой и гаснут; у клетки прихода — вспышка.
        final fx = theme.fx;
        final rnd = Random(5);
        for (var k = 0; k <= 26; k++) {
          final tt = t - k * 0.02;
          if (tt <= 0) break;
          final age = k / 26;
          final p = at(tt);
          final drift = Offset((rnd.nextDouble() - 0.5) * r * 1.4, (rnd.nextDouble() * 0.5 + age * 1.6) * r);
          final color = k.isEven ? const Color(0xFFFFD56A) : const Color(0xFF9FE0FF);
          if (fx == null) {
            canvas.drawCircle(p + drift, r * 0.12 * (1 - age), Paint()..color = color.withValues(alpha: 1 - age));
            continue;
          }
          paintSprite(
            canvas,
            fx[k % 3 == 0 ? 'star_06' : 'star_04'],
            p + drift,
            r * (1.2 - age * 0.8),
            color,
            alpha: 1 - age,
          );
        }
        if (t > 0.85) {
          final l = (t - 0.85) / 0.15;
          paintSprite(canvas, fx?['magic_03'], at(1), r * (1 + 3 * l), const Color(0xFFFFF2C4), alpha: 1 - l * 0.6);
          paintSprite(
            canvas,
            fx?['circle_02'],
            at(1),
            r * (0.5 + 3 * l),
            const Color(0xFFFFD56A),
            alpha: 0.7 * (1 - l),
          );
        }
      case 'magic':
        // Фигура не летит, а исчезает в вихре и проявляется на новой клетке
        // ([teleports]); по пути — редкие блики.
        final fx = theme.fx;
        final a = at(0);
        final b = at(1);
        const violet = Color(0xFFB98CFF);
        if (t < 0.6) {
          paintSprite(canvas, fx?['twirl_01'], a, r * 3.2, violet, alpha: (1 - t / 0.6) * 0.9, angle: t * 12);
        }
        if (t > 0.3) {
          final k = (t - 0.3) / 0.7;
          paintSprite(canvas, fx?['twirl_01'], b, r * 3.2, violet, alpha: (1 - k) * 0.9, angle: -t * 12);
          paintSprite(canvas, fx?['magic_05'], b, r * 3, const Color(0xFFD9C2FF), alpha: 0.6 * (1 - k));
        }
        final rnd = Random(7);
        for (var k = 0; k < 10; k++) {
          final at0 = rnd.nextDouble();
          final life = ((t - 0.15 - at0 * 0.3) / 0.4).clamp(0.0, 1.0);
          final jitter = Offset((rnd.nextDouble() - 0.5) * r, (rnd.nextDouble() - 0.5) * r);
          paintSprite(
            canvas,
            fx?['star_04'],
            at(at0) + jitter,
            r * 0.7,
            const Color(0xFFD9C2FF),
            alpha: sin(life * pi),
          );
        }
      case 'shadow':
        // Тёмные силуэты фигуры тянутся за ней и тают; клетка ухода темнеет.
        final q = r / 0.38;
        final shade = !lightBoard(theme) ? const Color(0xFF000000) : const Color(0xFF0B0E1E);
        paintSprite(
          canvas,
          theme.fx?['smoke_04'],
          at(0) + Offset(0, q * 0.2),
          q * 1.3,
          shade,
          alpha: 0.5 * (1 - t),
          angle: t * 2,
          add: false,
        );
        final fade = 1 - ((t - 0.75) / 0.25).clamp(0.0, 1.0);
        for (var k = 5; k >= 1; k--) {
          final tt = t - k * 0.07;
          if (tt <= 0) continue;
          final alpha = 0.45 * (1 - k / 6) * fade;
          if (piece == null) {
            canvas.drawCircle(at(tt), r * 0.8, Paint()..color = shade.withValues(alpha: alpha));
            continue;
          }
          canvas.saveLayer(
            null,
            Paint()..colorFilter = ColorFilter.mode(shade.withValues(alpha: alpha), BlendMode.srcIn),
          );
          piece(at(tt));
          canvas.restore();
        }
      case 'ink':
        // Мазок кисти под фигурой по дуге прыжка; к концу высыхает в тонкую
        // линию, на клетке прихода — клякса с брызгами.
        final q = r / 0.38;
        final ink = !lightBoard(theme) ? const Color(0xFFE9E6FF) : const Color(0xFF16183A);
        final dry = ((t - 0.6) / 0.4).clamp(0.0, 1.0);
        Offset p(double x) => at(x) + Offset(0, q * 0.3);
        final paint = Paint()
          ..strokeCap = StrokeCap.round
          ..color = ink.withValues(alpha: 0.9 - 0.5 * dry);
        const n = 40;
        for (var i = 0; i < n; i++) {
          final k0 = t * i / n;
          final k1 = t * (i + 1) / n;
          final full = 1.5 + sin(k0 * pi) * q * 0.14 * (1 - k0 * 0.4);
          paint.strokeWidth = full + (1.3 - full) * dry;
          canvas.drawLine(p(k0), p(k1), paint);
        }
        if (t > 0.7) {
          final s = Curves.easeOut.transform(((t - 0.7) / 0.2).clamp(0.0, 1.0));
          final e = p(1);
          paintSprite(
            canvas,
            theme.fx?['dirt_02'],
            e,
            q * 0.55 * s,
            ink,
            alpha: 0.85 - 0.4 * dry,
            angle: 1.2,
            add: false,
          );
          final rnd = Random(9);
          final drop = Paint()..color = ink.withValues(alpha: 0.85 - 0.5 * dry);
          for (var i = 0; i < 6; i++) {
            final a = rnd.nextDouble() * pi * 2;
            final d = q * (0.25 + rnd.nextDouble() * 0.3) * s;
            canvas.drawCircle(e + Offset(cos(a) * d, sin(a) * d * 0.6), 1 + rnd.nextDouble() * 2.5, drop);
          }
        }
      case 'flame':
        // Огненный хвост с угольками; на клетке прихода — вспышка жара.
        final q = r / 0.38;
        final fx = theme.fx;
        final rnd = Random(4);
        for (var k = 0; k < 22; k++) {
          final tt = t - k * 0.025;
          if (tt <= 0) break;
          final age = k / 22;
          final p = at(tt);
          final up = age * q * 0.9;
          final jx = (rnd.nextDouble() - 0.5) * q * 0.15;
          final angle = rnd.nextDouble() * 6;
          final ex = (rnd.nextDouble() - 0.5) * q * 0.6;
          final ember = rnd.nextDouble() > 0.4;
          if (fx == null) {
            canvas.drawCircle(
              p + Offset(jx, q * 0.1 - up),
              q * (0.25 - 0.18 * age),
              Paint()..color = const Color(0xFFFF8A2A).withValues(alpha: 0.6 * (1 - age)),
            );
            continue;
          }
          paintSprite(
            canvas,
            fx['smoke_04'],
            p + Offset(jx, q * 0.1 - up),
            q * (0.6 - 0.4 * age),
            k.isEven ? const Color(0xFFFF7A1A) : const Color(0xFFFFC23D),
            alpha: 0.7 * (1 - age),
            angle: angle,
          );
          if (ember) {
            paintSprite(
              canvas,
              fx['star_04'],
              p + Offset(ex, -up * 1.3),
              q * 0.12,
              const Color(0xFFFFB347),
              alpha: 1 - age,
            );
          }
        }
        if (t > 0.8) {
          final l = (t - 0.8) / 0.2;
          paintSprite(
            canvas,
            fx?['light_01'],
            at(1),
            q * 2 * Curves.easeOut.transform(l),
            const Color(0xFFFF9A3C),
            alpha: 0.8 * (1 - l * 0.5),
          );
          paintSprite(
            canvas,
            fx?['flare_01'],
            at(1),
            q * 1.2 * (1 - l * 0.5),
            const Color(0xFFFFE0A0),
            alpha: 1 - l * 0.5,
          );
        }
      case 'ripple':
        // Фигура уходит как в воду: круги на клетке ухода и прихода, брызги.
        final q = r / 0.38;
        final water = !lightBoard(theme) ? const Color(0xFFBFE6FF) : const Color(0xFF4F8FBF);
        double seg(double a, double b) => ((t - a) / (b - a)).clamp(0.0, 1.0);
        for (var i = 0; i < 3; i++) {
          final k = seg(i * 0.1, 0.5 + i * 0.1);
          if (k > 0 && k < 1) {
            paintSprite(
              canvas,
              theme.fx?['circle_02'],
              at(0) + Offset(0, q * 0.25),
              q * (0.3 + 1.4 * Curves.easeOut.transform(k)),
              water,
              alpha: 0.8 * (1 - k),
              add: !lightBoard(theme),
            );
          }
          final e = seg(0.55 + i * 0.1, 0.95 + i * 0.1);
          if (e > 0 && e < 1) {
            paintSprite(
              canvas,
              theme.fx?['circle_02'],
              at(1) + Offset(0, q * 0.25),
              q * (0.3 + 1.4 * Curves.easeOut.transform(e)),
              water,
              alpha: 0.9 * (1 - e),
              add: !lightBoard(theme),
            );
          }
        }
        final s = seg(0.6, 0.95);
        if (s > 0 && s < 1) {
          final rnd = Random(11);
          final drop = Paint()..color = water.withValues(alpha: 1 - s);
          for (var i = 0; i < 8; i++) {
            final a = -pi * (0.1 + rnd.nextDouble() * 0.8);
            final v = q * (0.5 + rnd.nextDouble() * 0.5);
            canvas.drawCircle(
              at(1) + Offset(cos(a) * v * s, q * 0.2 + sin(a) * v * s + s * s * q * 0.8),
              max(1.5, q * 0.03),
              drop,
            );
          }
        }
      case 'wind':
        // Штрихи воздуха за фигурой и пара листьев, сорванных с клетки.
        final q = r / 0.38;
        final d = at(1) - at(0);
        final ang = atan2(d.dy, d.dx);
        final air = !lightBoard(theme) ? const Color(0xFFEBF5FF) : const Color(0xFF5A6A80);
        final rnd = Random(6);
        final stroke = Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = max(1.5, q * 0.03);
        for (var i = 0; i < 7; i++) {
          final k = 0.05 + rnd.nextDouble() * 0.9;
          final off = (rnd.nextDouble() - 0.5) * q * 0.8;
          final len = q * (0.5 + rnd.nextDouble() * 0.6);
          final age = t - k;
          if (age < 0) continue;
          final a = (1 - age * 2.2).clamp(0.0, 1.0);
          if (a <= 0) continue;
          final p = at(k);
          stroke.color = air.withValues(alpha: 0.75 * a);
          canvas
            ..save()
            ..translate(p.dx - sin(ang) * off, p.dy + cos(ang) * off - q * 0.15)
            ..rotate(ang)
            ..drawPath(
              Path()
                ..moveTo(-len, 0)
                ..quadraticBezierTo(-len * 0.4, -q * 0.07, 0, 0),
              stroke,
            )
            ..restore();
        }
        const leaves = [Color(0xFFE0A23A), Color(0xFF8FB04A), Color(0xFFC7652A)];
        for (var i = 0; i < 3; i++) {
          final k = (t * 1.3 - i * 0.12).clamp(0.0, 1.0);
          if (k <= 0 || k >= 1) continue;
          final p = at(0) + Offset(k * q * (1.6 + i * 0.4), -k * q * (1.6 - i * 0.3) + sin(k * 9 + i) * q * 0.1);
          canvas
            ..save()
            ..translate(p.dx, p.dy)
            ..rotate(k * 8 + i)
            ..drawOval(
              Rect.fromCenter(center: Offset.zero, width: q * 0.2, height: q * 0.1),
              Paint()..color = leaves[i].withValues(alpha: 1 - k),
            )
            ..restore();
        }
      case 'lightning':
        // Разряд бьёт из клетки в клетку, фигура переносится вспышкой
        // ([teleports]).
        final q = r / 0.38;
        final fx = theme.fx;
        final a = at(0);
        final b = at(1);
        final z = ((t - 0.12) / 0.33).clamp(0.0, 1.0);
        final f = 1 - ((t - 0.4) / 0.35).clamp(0.0, 1.0);
        if (z > 0 && f > 0) {
          final rnd = Random(1 + (t * 25).floor());
          final pts = [a];
          for (var i = 1; i < 9; i++) {
            pts.add(
              Offset.lerp(a, b, i / 9)! +
                  Offset((rnd.nextDouble() - 0.5) * q * 0.45, (rnd.nextDouble() - 0.5) * q * 0.45),
            );
          }
          pts.add(b);
          final n = (pts.length * Curves.easeOutCubic.transform(z)).ceil();
          final path = Path()..moveTo(a.dx, a.dy);
          for (var i = 1; i < n; i++) {
            path.lineTo(pts[i].dx, pts[i].dy);
          }
          for (final (w, c, al) in [
            (q * 0.12, const Color(0xFF4D8BFF), 0.45),
            (q * 0.05, const Color(0xFFBFDBFF), 0.9),
            (q * 0.02, const Color(0xFFFFFFFF), 1.0),
          ]) {
            canvas.drawPath(
              path,
              Paint()
                ..style = PaintingStyle.stroke
                ..strokeJoin = StrokeJoin.round
                ..strokeWidth = max(1.0, w)
                ..color = c.withValues(alpha: al * f),
            );
          }
          paintSprite(canvas, fx?['flare_01'], a, q * 1.1 * f, const Color(0xFFCFE6FF), alpha: f);
          if (z >= 1) paintSprite(canvas, fx?['magic_03'], b, q * 1.6, const Color(0xFF9FD0FF), alpha: f);
        }
        if (t > 0.42) {
          final k = ((t - 0.42) / 0.28).clamp(0.0, 1.0);
          paintSprite(canvas, fx?['light_01'], b, q * 2.2, const Color(0xFF9FD0FF), alpha: 0.8 * (1 - k));
        }
      case 'bats':
        // Стайка летучих мышей: машут крыльями и разлетаются от линии хода.
        final rnd = Random(13);
        for (var k = 1; k <= 7; k++) {
          final tt = t - k * 0.05;
          if (tt <= 0) break;
          final age = k / 7;
          final p = at(tt);
          final d = at(min(1, tt + 0.01)) - p;
          final n = d.distance == 0 ? Offset.zero : Offset(-d.dy, d.dx) / d.distance;
          final side = rnd.nextBool() ? 1.0 : -1.0;
          final spread = n * side * r * (0.3 + 1.4 * age) + Offset(0, -r * 0.8 * age);
          final flap = sin(t * 46 + k * 1.9);
          _bat(canvas, p + spread, r * (0.62 - age * 0.22), flap, theme.text.withValues(alpha: 0.92 * (1 - age * 0.6)));
        }
      case 'snow':
        final rnd = Random(17);
        final color = snowColor(theme);
        for (var k = 1; k <= 12; k++) {
          final tt = t - k * 0.03;
          if (tt <= 0) break;
          final age = k / 12;
          final drift = Offset((rnd.nextDouble() - 0.5) * r * 1.8, r * 1.1 * age);
          final size = r * (0.22 + rnd.nextDouble() * 0.16);
          snowflake(
            canvas,
            at(tt) + drift * age,
            size,
            rnd.nextDouble() * pi + t * 3,
            color.withValues(alpha: 0.95 * (1 - age * 0.7)),
          );
        }
    }
  }

  /// Летучая мышь размахом 2·[s]; [flap] — −1..1, крылья вверх-вниз.
  static void _bat(Canvas canvas, Offset c, double s, double flap, Color color) {
    final up = -0.28 * flap;
    final path = Path();
    Offset p(double x, double y) => c + Offset(x * s, y * s);
    void move(Offset o) => path.moveTo(o.dx, o.dy);
    void line(Offset o) => path.lineTo(o.dx, o.dy);
    void quad(Offset k, Offset o) => path.quadraticBezierTo(k.dx, k.dy, o.dx, o.dy);
    // Крыло с зубцами по нижнему краю и ухо — для каждой стороны зеркально.
    for (final m in [1.0, -1.0]) {
      move(p(0, -0.18));
      quad(p(m * 0.38, -0.46 + up), p(m * 1.0, -0.22 + up));
      quad(p(m * 0.8, 0.04), p(m * 0.62, 0.12 + up * 0.3));
      quad(p(m * 0.5, 0), p(m * 0.34, 0.18));
      quad(p(m * 0.18, 0.06), p(0, 0.3));
      path.close();
      move(p(m * 0.04, -0.16));
      line(p(m * 0.12, -0.36));
      line(p(m * 0.17, -0.12));
      path.close();
    }
    canvas.drawPath(path, Paint()..color = color);
  }

  /// Светлая ли доска в среднем — чтобы чернила, вода и ветер были тёмными
  /// на светлом дереве и светлыми на «Ночи» и «Неоне».
  static bool lightBoard(BoardTheme t) =>
      (t.squareLight.computeLuminance() + t.squareDark.computeLuminance()) / 2 > 0.3;

  /// Цвет снега: белый на тёмных досках, холодный голубой на светлых.
  static Color snowColor(BoardTheme theme) => theme.dark ? const Color(0xFFFFFFFF) : const Color(0xFF6E9CC2);

  /// Снежинка: шесть лучей с веточками. [s] — длина луча.
  static void snowflake(Canvas canvas, Offset c, double s, double angle, Color color) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = max(1.0, s * 0.18)
      ..strokeCap = StrokeCap.round;
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(angle);
    for (var i = 0; i < 6; i++) {
      canvas.drawLine(Offset.zero, Offset(0, -s), paint);
      canvas.drawLine(Offset(0, -s * 0.55), Offset(s * 0.28, -s * 0.8), paint);
      canvas.drawLine(Offset(0, -s * 0.55), Offset(-s * 0.28, -s * 0.8), paint);
      canvas.rotate(pi / 3);
    }
    canvas.restore();
  }

  static void _petal(Canvas canvas, Offset c, double s, double angle, Color color) {
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(angle);
    final p = Path()
      ..moveTo(0, -s)
      ..quadraticBezierTo(s * 0.9, -s * 0.2, 0, s)
      ..quadraticBezierTo(-s * 0.9, -s * 0.2, 0, -s)
      ..close();
    canvas.drawPath(p, Paint()..color = color);
    canvas.restore();
  }

  // ------------------------------------------------------------- победа

  /// Кадр праздника в экранных координатах [size] (низ — это низ экрана);
  /// [t] — 0..1, [unit] — масштаб частиц (сторона клетки). [stage] — где
  /// короли: «Падение короля» роняет короля проигравшего, «Корона» и
  /// «Звездопад» выделяют короля победителя.
  static void paintWin(
    Canvas canvas,
    Size size,
    double t,
    String kind,
    BoardTheme theme,
    double unit, {
    WinStage? stage,
  }) {
    final fade = t < 0.8 ? 1.0 : (1 - (t - 0.8) / 0.2);
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    switch (kind) {
      case 'fall':
        _fall(canvas, size, t, theme, unit, stage);
      case 'crown':
        _crown(canvas, size, t, fade, theme, unit, stage);
      case 'fireworks':
        _fireworks(canvas, size, t, fade, theme, unit);
      case 'starfall':
        _starfall(canvas, size, t, fade, theme, unit, stage);
      case 'triumph':
        _triumph(canvas, size, t, fade, theme, unit, stage);
      case 'bloom':
        _bloom(canvas, size, t, fade, theme, unit, stage);
      case 'snowfall':
        _snowfall(canvas, size, t, fade, theme, unit);
    }
    canvas.restore();
  }

  /// Длительность праздника.
  static Duration winDuration(String kind) => const Duration(milliseconds: 2800);

  /// Король проигравшего на доске не рисуется, пока идёт «Падение короля»:
  /// его рисует сам эффект — качается, падает и лежит.
  static bool hidesLoserKing(String kind) => kind == 'fall';

  /// Король победителя рисуется самим эффектом — поверх затемнения.
  static bool drawsWinnerKing(String kind) => const {'crown', 'starfall', 'triumph', 'bloom'}.contains(kind);

  static double _seg(double t, double a, double b) => ((t - a) / (b - a)).clamp(0.0, 1.0);

  static void _dim(Canvas canvas, Size s, double a) {
    if (a <= 0) return;
    canvas.drawRect(Offset.zero & s, Paint()..color = const Color(0xFF080A14).withValues(alpha: a));
  }

  /// Король качается, падает набок; пыль и ударная волна. Лежит до конца.
  static void _fall(Canvas canvas, Size s, double t, BoardTheme theme, double unit, WinStage? st) {
    _dim(canvas, s, 0.35 * _seg(t, 0, 0.3) * (1 - _seg(t, 0.85, 1) * 0.4));
    final r = st?.loserKing;
    final side = st?.loser;
    if (r == null || side == null) return;
    final fx = theme.fx;
    // Ось — нижний правый угол фигуры: король валится вправо.
    final pivot = Offset(r.center.dx + r.width * 0.3, r.bottom - r.height * 0.08);
    final wobble = t < 0.3 ? sin(t * 50) * 0.07 * _seg(t, 0, 0.1) : 0.0;
    final f = Curves.easeIn.transform(_seg(t, 0.3, 0.52));
    // Удар о доску — короткий отскок.
    final bounce = t > 0.52 ? sin(_seg(t, 0.52, 0.62) * pi) * 0.12 : 0.0;
    canvas
      ..save()
      ..translate(pivot.dx, pivot.dy)
      ..rotate(wobble + f * 1.45 - bounce)
      ..translate(-pivot.dx, -pivot.dy);
    paintPiece(canvas, r, Role.king, side, PieceColors.of(theme, side));
    canvas.restore();
    final k = _seg(t, 0.5, 1);
    if (k <= 0 || fx == null) return;
    final e = Curves.easeOutCubic.transform(k);
    final ground = Offset(pivot.dx + r.width * 0.35, pivot.dy);
    paintSprite(canvas, fx['circle_02'], ground, unit * (0.4 + 4 * e), const Color(0xFFF3E3C0), alpha: 0.9 * (1 - k));
    final rnd = Random(5);
    for (var i = 0; i < 8; i++) {
      final a = -pi * rnd.nextDouble();
      final d = e * unit * (0.6 + rnd.nextDouble() * 1.2);
      paintSprite(
        canvas,
        fx['smoke_04'],
        ground + Offset(cos(a) * d * 1.3, sin(a) * d * 0.45),
        unit * (0.8 + k * 1.3),
        const Color(0xFFD9C7A3),
        alpha: 0.55 * (1 - k),
        angle: rnd.nextDouble() * 6,
        add: false,
      );
    }
    paintSprite(
      canvas,
      fx['dirt_02'],
      ground,
      unit * (0.3 + 1.6 * e),
      const Color(0xFF8C6F4A),
      alpha: 0.75 * (1 - k),
      add: false,
    );
  }

  /// Сияние и корона, опускающаяся на короля победителя.
  static void _crown(Canvas canvas, Size s, double t, double fade, BoardTheme theme, double unit, WinStage? st) {
    _dim(canvas, s, 0.45 * _seg(t, 0, 0.25) * fade);
    final r = st?.winnerKing;
    final side = st?.winner;
    final fx = theme.fx;
    final c = r?.center ?? Offset(s.width / 2, s.height / 2);
    // Макушка: у бюста и у фигуры голова — верхняя пятая часть клетки.
    final top = Offset(c.dx, (r?.top ?? c.dy - unit / 2) + (r?.height ?? unit) * 0.1);
    final g = _seg(t, 0.1, 0.6);
    // Лучи и свет за королём.
    canvas
      ..save()
      ..translate(c.dx, c.dy)
      ..rotate(t * 0.6);
    final ray = Paint()..color = const Color(0xFFFFD782).withValues(alpha: 0.14 * g * fade);
    for (var i = 0; i < 12; i++) {
      canvas
        ..rotate(pi / 6)
        ..drawPath(
          Path()
            ..moveTo(0, 0)
            ..lineTo(-unit * 0.25, -s.longestSide)
            ..lineTo(unit * 0.25, -s.longestSide)
            ..close(),
          ray,
        );
    }
    canvas.restore();
    paintSprite(
      canvas,
      fx?['light_01'],
      c,
      unit * 4 * Curves.easeOut.transform(g),
      const Color(0xFFF2B35B),
      alpha: 0.7 * g * fade,
    );
    // Король поверх затемнения — главный на доске.
    if (r != null && side != null) {
      paintPiece(canvas, r, Role.king, side, PieceColors.of(theme, side), lifted: true);
    }
    // Корона опускается сверху и садится на короля.
    final d = Curves.easeOutQuart.transform(_seg(t, 0.15, 0.6));
    final crownAt = Offset(top.dx, -unit + (top.dy + unit) * d);
    // Корона остаётся на короле и после праздника.
    _paintCrown(canvas, crownAt, unit * 0.72, fx, 1);
    final l = _seg(t, 0.55, 0.8);
    if (l > 0 && l < 1) {
      paintSprite(canvas, fx?['magic_03'], top, unit * (0.5 + 2.4 * l), const Color(0xFFFFF1C2), alpha: 1 - l);
    }
    if (t > 0.6) {
      for (var i = 0; i < 8; i++) {
        final a = i / 8 * pi * 2 + t * 1.5;
        final rr = unit * (1.3 + 0.2 * (i % 3));
        final tw = sin(t * 14 + i * 1.7).abs();
        paintSprite(
          canvas,
          fx?[i.isEven ? 'star_06' : 'star_07'],
          c + Offset(cos(a) * rr, sin(a) * rr * 0.75),
          unit * (0.3 + 0.4 * tw),
          const Color(0xFFFFE2A0),
          alpha: tw * _seg(t, 0.6, 0.7) * fade,
        );
      }
    }
  }

  /// Корона: нарисованная (`assets/fx/crown.png`), пока её нет — простая.
  static void _paintCrown(Canvas canvas, Offset bottomCenter, double w, FxSprites? fx, double fade) {
    final img = fx?['crown'];
    if (img != null) {
      final h = w * img.height / img.width;
      canvas.drawImageRect(
        img,
        Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
        Rect.fromLTWH(bottomCenter.dx - w / 2, bottomCenter.dy - h * 0.85, w, h),
        Paint()
          ..filterQuality = FilterQuality.medium
          ..color = Color.fromRGBO(255, 255, 255, fade),
      );
      return;
    }
    final u = w / 52;
    final p = Path()
      ..moveTo(-24 * u, 0)
      ..lineTo(-26 * u, -18 * u)
      ..lineTo(-13 * u, -9 * u)
      ..lineTo(0, -25 * u)
      ..lineTo(13 * u, -9 * u)
      ..lineTo(26 * u, -18 * u)
      ..lineTo(24 * u, 0)
      ..close();
    canvas
      ..save()
      ..translate(bottomCenter.dx, bottomCenter.dy);
    canvas.drawPath(p, Paint()..color = const Color(0xFFF2C14E).withValues(alpha: fade));
    canvas.drawPath(
      p,
      Paint()
        ..color = const Color(0xFF5A3A0C).withValues(alpha: fade)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5 * u,
    );
    canvas.restore();
  }

  /// Падающие звёзды с хвостами; король победителя — в сиянии.
  static void _starfall(Canvas canvas, Size s, double t, double fade, BoardTheme theme, double unit, WinStage? st) {
    _dim(canvas, s, 0.4 * _seg(t, 0, 0.2) * fade);
    final fx = theme.fx;
    final r = st?.winnerKing;
    final side = st?.winner;
    if (r != null && side != null) {
      paintSprite(
        canvas,
        fx?['light_01'],
        r.center,
        unit * 3.2,
        const Color(0xFF9FD0FF),
        alpha: 0.55 * _seg(t, 0.2, 0.6) * fade,
      );
      paintPiece(canvas, r, Role.king, side, PieceColors.of(theme, side), lifted: true);
    }
    const colors = [Color(0xFFFFE28A), Color(0xFF9FD0FF), Color(0xFFFFB3D1), Color(0xFFFFFFFF)];
    final rnd = Random(4);
    for (var i = 0; i < 30; i++) {
      final start = rnd.nextDouble() * 0.7;
      final speed = 0.7 + rnd.nextDouble() * 0.6;
      final x0 = rnd.nextDouble() * s.width * 1.3 - s.width * 0.1;
      final k = (t - start) * speed * 2.2;
      if (k < 0 || k > 1.15) continue;
      final p = Offset(x0 - k * s.width * 0.3, -unit + k * (s.height + unit * 2));
      final color = colors[i % colors.length];
      if (fx == null) {
        _star(canvas, p, unit * 0.2, color.withValues(alpha: fade));
        continue;
      }
      for (var j = 1; j < 6; j++) {
        paintSprite(
          canvas,
          fx['star_01'],
          p + Offset(j * unit * 0.12, -j * unit * 0.36),
          unit * (0.42 - j * 0.05),
          color,
          alpha: (0.5 - j * 0.08) * fade,
        );
      }
      paintSprite(canvas, fx['star_06'], p, unit * (0.6 + 0.15 * sin(t * 30 + i)), color, alpha: fade);
    }
  }

  /// Снегопад: хлопья падают медленнее конфетти и качаются; между ними
  /// мерцают золотые звёздочки.
  static void _snowfall(Canvas canvas, Size s, double t, double fade, BoardTheme theme, double unit) {
    final rnd = Random(41);
    final snow = snowColor(theme);
    for (var i = 0; i < 70; i++) {
      final x0 = rnd.nextDouble() * s.width;
      final y0 = -rnd.nextDouble() * s.height * 0.7 - unit;
      final speed = s.height * (0.55 + rnd.nextDouble() * 0.5);
      final sway = unit * (0.3 + rnd.nextDouble() * 0.6);
      final phase = rnd.nextDouble() * pi * 2;
      final big = rnd.nextDouble() < 0.35;
      final y = y0 + speed * t;
      if (y < -unit || y > s.height + unit) continue;
      final c = Offset(x0 + sin(t * 5 + phase) * sway, y);
      if (big) {
        snowflake(canvas, c, unit * 0.22, phase + t * 2, snow.withValues(alpha: 0.95 * fade));
      } else {
        canvas.drawCircle(
          c,
          unit * 0.07,
          Paint()
            ..color = snow.withValues(alpha: 0.85 * fade)
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, unit * 0.03),
        );
      }
    }
    for (var i = 0; i < 9; i++) {
      final c = Offset(s.width * (0.1 + rnd.nextDouble() * 0.8), s.height * (0.1 + rnd.nextDouble() * 0.6));
      final tw = sin((t * 6 + rnd.nextDouble() * 6) * pi).abs();
      _star(canvas, c, unit * 0.18 * (0.5 + 0.5 * tw), theme.accent.withValues(alpha: fade * (0.3 + 0.7 * tw)));
    }
  }

  /// Четырёхлучевая звёздочка-блик.
  static void _star(Canvas canvas, Offset c, double s, Color color) {
    final p = Path()
      ..moveTo(c.dx, c.dy - s)
      ..quadraticBezierTo(c.dx, c.dy, c.dx + s, c.dy)
      ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy + s)
      ..quadraticBezierTo(c.dx, c.dy, c.dx - s, c.dy)
      ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy - s)
      ..close();
    canvas.drawPath(p, Paint()..color = color);
  }

  /// «Триумф» (набор «Рим»): лучи, лавровый венок опускается на короля
  /// победителя, сверху сыплются лепестки роз.
  static void _triumph(Canvas canvas, Size s, double t, double fade, BoardTheme theme, double unit, WinStage? st) {
    _dim(canvas, s, 0.45 * _seg(t, 0, 0.25) * fade);
    final r = st?.winnerKing;
    final side = st?.winner;
    final fx = theme.fx;
    final c = r?.center ?? Offset(s.width / 2, s.height / 2);
    final g = _seg(t, 0.1, 0.55);
    paintSprite(
      canvas,
      fx?['light_01'],
      c,
      unit * 4.2 * Curves.easeOut.transform(g),
      const Color(0xFFF2C46B),
      alpha: 0.75 * g * fade,
    );
    if (r != null && side != null) {
      paintPiece(canvas, r, Role.king, side, PieceColors.of(theme, side), lifted: true);
    }
    // Венок: опускается на голову и остаётся.
    final head = Offset(c.dx, (r?.top ?? c.dy - unit / 2) + (r?.height ?? unit) * 0.2);
    final d = Curves.easeOutQuart.transform(_seg(t, 0.15, 0.6));
    _laurel(canvas, Offset(head.dx, -unit + (head.dy + unit) * d), unit * 0.95);
    final l = _seg(t, 0.55, 0.8);
    if (l > 0 && l < 1) {
      paintSprite(canvas, fx?['magic_03'], head, unit * (0.5 + 2.4 * l), const Color(0xFFFFF1C2), alpha: 1 - l);
    }
    // Лепестки роз.
    final rnd = Random(12);
    const roses = [Color(0xFFD7263D), Color(0xFFF46036), Color(0xFFFFB3C1)];
    for (var i = 0; i < 36; i++) {
      final start = rnd.nextDouble() * 0.6;
      final x0 = rnd.nextDouble() * s.width;
      final speed = 0.6 + rnd.nextDouble() * 0.5;
      final k = (t - start) * speed * 1.6;
      if (k < 0 || k > 1.1) continue;
      final p = Offset(x0 + sin(t * 6 + i) * unit * 0.4, -unit + k * (s.height + unit * 2));
      _petal(
        canvas,
        p,
        unit * 0.16,
        rnd.nextDouble() * pi + t * 5,
        roses[i % roses.length].withValues(alpha: 0.95 * fade),
      );
    }
  }

  /// Лавровый венок: две ветви листьев дугой, сходятся спереди.
  static void _laurel(Canvas canvas, Offset center, double w) {
    final leaf = Paint()..color = const Color(0xFF8DB04A);
    final leafDark = Paint()..color = const Color(0xFF5E7F2A);
    final edge = Paint()
      ..color = const Color(0xFF2F3D14)
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.025;
    for (final dir in [-1.0, 1.0]) {
      for (var i = 0; i < 7; i++) {
        // Дуга от затылка (вверху) к лбу (внизу спереди).
        final a = pi * (0.15 + i * 0.11);
        final p = center + Offset(dir * sin(a) * w * 0.5, -cos(a) * w * 0.22);
        canvas
          ..save()
          ..translate(p.dx, p.dy)
          ..rotate(dir * (a - pi / 2) + (dir > 0 ? 0 : pi));
        final path = Path()
          ..moveTo(0, 0)
          ..quadraticBezierTo(w * 0.09, -w * 0.07, w * 0.2, 0)
          ..quadraticBezierTo(w * 0.09, w * 0.07, 0, 0)
          ..close();
        canvas
          ..drawPath(path, i.isEven ? leaf : leafDark)
          ..drawPath(path, edge)
          ..restore();
      }
    }
    // Лента спереди.
    canvas.drawCircle(center + Offset(0, w * 0.2), w * 0.07, Paint()..color = const Color(0xFFC0392B));
  }

  /// «Цветение» (набор «Лес»): от краёв доски растут лозы, распускаются
  /// цветы, король победителя — в мягком зелёном свете, вьются светлячки.
  static void _bloom(Canvas canvas, Size s, double t, double fade, BoardTheme theme, double unit, WinStage? st) {
    _dim(canvas, s, 0.4 * _seg(t, 0, 0.25) * fade);
    final fx = theme.fx;
    final r = st?.winnerKing;
    final side = st?.winner;
    final c = r?.center ?? Offset(s.width / 2, s.height / 2);
    paintSprite(canvas, fx?['light_01'], c, unit * 3.6 * _seg(t, 0.2, 0.6), const Color(0xFF9FE0BC), alpha: 0.6 * fade);
    if (r != null && side != null) {
      paintPiece(canvas, r, Role.king, side, PieceColors.of(theme, side), lifted: true);
    }
    final grow = Curves.easeOutCubic.transform(_seg(t, 0.05, 0.6));
    final rnd = Random(21);
    final stem = Paint()
      ..color = const Color(0xFF3F7A3A).withValues(alpha: fade)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = unit * 0.08;
    // Лозы волной вдоль краёв доски — от углов к серединам сторон; середина
    // доски с фигурами остаётся открытой.
    final m = unit * 0.18;
    final corners = [Offset(m, m), Offset(s.width - m, m), Offset(s.width - m, s.height - m), Offset(m, s.height - m)];
    var v = 0;
    for (var e = 0; e < 4; e++) {
      final a0 = corners[e];
      final a1 = corners[(e + 1) % 4];
      final dir = a1 - a0;
      final normal = Offset(-dir.dy, dir.dx) / dir.distance;
      for (final (from, to) in [(a0, Offset.lerp(a0, a1, 0.48)!), (a1, Offset.lerp(a1, a0, 0.48)!)]) {
        v++;
        Offset at(double x) => Offset.lerp(from, to, x)! + normal * sin(x * pi * 3) * unit * 0.22;
        final path = Path()..moveTo(from.dx, from.dy);
        const steps = 30;
        for (var i = 1; i <= steps * grow; i++) {
          final p = at(i / steps);
          path.lineTo(p.dx, p.dy);
        }
        canvas.drawPath(path, stem);
        for (var i = 1; i < 7; i++) {
          final x = i / 7;
          if (x > grow) break;
          final p = at(x);
          final tangent = at(min(1, x + 0.02)) - p;
          final ang = atan2(tangent.dy, tangent.dx) + (i.isEven ? 0.9 : -0.9);
          final size = unit * 0.24 * _seg(grow, x, x + 0.12);
          canvas
            ..save()
            ..translate(p.dx, p.dy)
            ..rotate(ang);
          canvas.drawPath(
            Path()
              ..moveTo(0, 0)
              ..quadraticBezierTo(size * 0.5, -size * 0.45, size * 1.4, 0)
              ..quadraticBezierTo(size * 0.5, size * 0.45, 0, 0),
            Paint()..color = const Color(0xFF6FAE5A).withValues(alpha: fade),
          );
          canvas.restore();
          if (i.isOdd) {
            final b = Curves.easeOutBack.transform(_seg(t, 0.25 + x * 0.3 + rnd.nextDouble() * 0.05, 0.45 + x * 0.3));
            if (b > 0) _flower(canvas, p, unit * 0.2 * b, (i + v).isEven, fade);
          }
        }
      }
    }
    // Венок цветов вокруг короля победителя.
    for (var i = 0; i < 7; i++) {
      final a = i / 7 * pi * 2 - pi / 2;
      final b = Curves.easeOutBack.transform(_seg(t, 0.35 + i * 0.04, 0.6 + i * 0.04));
      if (b > 0) _flower(canvas, c + Offset(cos(a), sin(a)) * unit * 0.72, unit * 0.2 * b, i.isEven, fade);
    }
    // Светлячки.
    for (var i = 0; i < 10; i++) {
      final ph = rnd.nextDouble() * pi * 2;
      final p = Offset(
        s.width * (0.1 + rnd.nextDouble() * 0.8) + sin(t * 4 + ph) * unit * 0.3,
        s.height * (0.1 + rnd.nextDouble() * 0.8) + cos(t * 3 + ph) * unit * 0.3,
      );
      paintSprite(
        canvas,
        fx?['light_01'],
        p,
        unit * 0.7,
        const Color(0xFFE6FF96),
        alpha: max(0.0, sin(t * 9 + ph)) * _seg(t, 0.3, 0.5) * fade,
      );
    }
  }

  /// Пятилепестковый цветок: белый или розовый с жёлтой серединкой.
  static void _flower(Canvas canvas, Offset c, double r, bool white, double fade) {
    final petal = Paint()..color = (white ? const Color(0xFFF7F3E8) : const Color(0xFFF4A6C6)).withValues(alpha: fade);
    for (var i = 0; i < 5; i++) {
      final a = i / 5 * pi * 2;
      canvas.drawCircle(c + Offset(cos(a), sin(a)) * r * 0.6, r * 0.5, petal);
    }
    canvas.drawCircle(c, r * 0.35, Paint()..color = const Color(0xFFF2C14E).withValues(alpha: fade));
  }

  /// Залпы: ракета с хвостом, вспышка, кольцо и разлёт звёзд.
  static void _fireworks(Canvas canvas, Size s, double t, double fade, BoardTheme theme, double unit) {
    _dim(canvas, s, 0.55 * _seg(t, 0, 0.15) * fade);
    final fx = theme.fx;
    final colors = [theme.accent, ...theme.particles, const Color(0xFF6FD3FF), const Color(0xFFFF6FA0)];
    final rnd = Random(33);
    const starts = [0.0, 0.14, 0.28, 0.42, 0.56];
    for (var b = 0; b < starts.length; b++) {
      final c = Offset(s.width * (0.2 + rnd.nextDouble() * 0.6), s.height * (0.15 + rnd.nextDouble() * 0.35));
      final color = colors[b % colors.length];
      final local = (t - starts[b]) / 0.4;
      if (local <= 0 || local >= 1) continue;
      if (local < 0.28) {
        // Взлёт.
        final p = _seg(local, 0, 0.28);
        final y = s.height + (c.dy - s.height) * Curves.easeOut.transform(p);
        paintSprite(canvas, fx?['trace_06'], Offset(c.dx, y + unit * 0.7), unit * 1.6, color, alpha: 0.9 * fade);
        paintSprite(canvas, fx?['star_04'], Offset(c.dx, y), unit * 0.6, const Color(0xFFFFFFFF), alpha: fade);
        continue;
      }
      final e = _seg(local, 0.28, 1);
      final ee = Curves.easeOutCubic.transform(e);
      if (e < 0.2) {
        paintSprite(canvas, fx?['flare_01'], c, unit * 4 * (1 - e * 4), const Color(0xFFFFFFFF), alpha: fade);
      }
      paintSprite(canvas, fx?['circle_02'], c, unit * (0.3 + 3 * ee), color, alpha: 0.5 * (1 - e) * fade);
      final radius = min(s.width, s.height) * (0.17 + 0.06 * (b % 2)) * ee;
      for (var k = 0; k < 22; k++) {
        final a = k / 22 * pi * 2;
        final p = c + Offset(cos(a), sin(a)) * radius + Offset(0, unit * 0.8 * e * e);
        if (fx == null) {
          // Спрайты ещё грузятся — точки, чтобы было видно хоть что-то.
          canvas.drawCircle(p, unit * 0.07, Paint()..color = color.withValues(alpha: (1 - e) * fade));
          continue;
        }
        paintSprite(canvas, fx['star_04'], p, unit * (0.7 - 0.5 * e), color, alpha: (1 - e) * fade);
        paintSprite(canvas, fx['star_01'], p, unit * 0.22, const Color(0xFFFFFFFF), alpha: 0.8 * (1 - e) * fade);
      }
    }
  }
}

/// Где короли в момент праздника (прямоугольники фигур в координатах
/// кадра). Без них «Падение короля» и «Корона» только затемняют доску.
@immutable
final class WinStage {
  const WinStage({this.winner, this.winnerKing, this.loserKing});

  final Side? winner;
  Side? get loser => winner?.opposite;
  final Rect? winnerKing;
  final Rect? loserKing;
}
