import 'dart:math';
import 'dart:ui' as ui;

import 'package:chess/features/board/board_effects.dart';
import 'package:chess/features/board/board_geometry.dart';
import 'package:chess/features/board/board_scene.dart';
import 'package:chess/features/board/board_theme.dart';
import 'package:chess/features/board/fx_sprites.dart';
import 'package:chess/features/board/piece_shapes.dart';
import 'package:chess_engine/chess_engine.dart';
import 'package:flutter/widgets.dart';

/// Анимируемые величины, которые меняются каждый кадр.
@immutable
final class BoardAnim {
  const BoardAnim({
    this.flightT = 1,
    this.pulse = 0,
    this.drag,
    this.dragFrom,
    this.celebrateT,
    this.reduceMotion = false,
    this.ghostTargets = const {},
    this.winner,
    this.battleT,
    this.battlePending = false,
    this.dragAssist = 'off',
    this.dragMouse = false,
  });

  /// 0..1 — ход перелёта `scene.flight`.
  final double flightT;

  /// 0..1 — пульсация подсветки целей.
  final double pulse;

  /// Фигура под пальцем при перетаскивании.
  final Offset? drag;
  final Square? dragFrom;

  /// 0..1 — праздник победы.
  final double? celebrateT;
  final bool reduceMotion;

  /// Цели фигуры в руке — подсвечиваются, пока её тащат.
  final Set<Square> ghostTargets;

  /// Победитель партии — для праздника. `null` — по позиции (мат).
  final Side? winner;

  /// 0..1 — бой при взятии: идёт после хода, взятая фигура исчезает в нём.
  final double? battleT;

  /// Фигура летит на взятие, а после — бой: взятая пока не гаснет.
  final bool battlePending;

  /// Подсказка, пока фигуру тащат: `loupe` — лупа, `lift` — фигура крупно
  /// над пальцем, `off` — обычно.
  final String dragAssist;

  /// Тащат мышью: фигура обычного размера прямо под курсором.
  final bool dragMouse;
}

/// Длительность боя при взятии.
const Duration kBattleDuration = Duration(milliseconds: 1500);

/// Доля боя, на которой клинок достаёт защитника.
const double kBattleHit = 0.4;

class BoardPainter extends CustomPainter {
  BoardPainter({
    required this.scene,
    required this.theme,
    required this.anim,
    this.devicePixelRatio = 0,
    this.coordinates = true,
  });

  /// Плотность экрана: с ней рамка и клетки кэшируются картинкой, и кадр
  /// анимации их не перерисовывает. 0 — без кэша (голдены, превью).
  final double devicePixelRatio;

  /// Буквы и цифры по краю доски.
  final bool coordinates;

  final BoardScene scene;
  final BoardTheme theme;
  final BoardAnim anim;

  @override
  void paint(Canvas canvas, Size size) {
    final g = BoardGeometry(size, viewer: scene.viewer);
    _paintBackground(canvas, size, g);
    _paintMarks(canvas, g);
    _paintPieces(canvas, g);
    _paintTargets(canvas, g);
    _paintHint(canvas, g);
    _paintFlight(canvas, g);
    _paintBattle(canvas, size, g);
    _paintDrag(canvas, g);
    _paintLoupe(canvas, size, g);
    _paintWin(canvas, size, g);
  }

  PieceColors _colors(Side side) => PieceColors.of(theme, side);

  // ----------------------------------------------------------------- фон

  /// Рамка, клетки и подписи не меняются от кадра к кадру — рисуем их один
  /// раз в картинку и дальше только выводим её.
  void _paintBackground(Canvas canvas, Size size, BoardGeometry g) {
    final dpr = devicePixelRatio;
    if (dpr <= 0 || size.isEmpty) {
      _paintBoard(canvas, g);
      return;
    }
    final look = (identityHashCode(theme), scene.viewer, coordinates, dpr);
    final key = (size, look);
    var image = _backgrounds.get(key);
    if (image == null && _resizing(look)) {
      _paintBoard(canvas, g);
      return;
    }
    if (image == null) {
      final rec = ui.PictureRecorder();
      final c = Canvas(rec)..scale(dpr);
      _paintBoard(c, g);
      final picture = rec.endRecording();
      image = picture.toImageSync((size.width * dpr).ceil(), (size.height * dpr).ceil());
      picture.dispose();
      _backgrounds.put(key, image);
    }
    canvas.drawImageRect(
      image,
      Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
      Rect.fromLTWH(0, 0, image.width / dpr, image.height / dpr),
      Paint()..filterQuality = FilterQuality.medium,
    );
  }

  void _paintBoard(Canvas canvas, BoardGeometry g) {
    final outer = RRect.fromRectAndRadius(g.board, Radius.circular(g.sq * 0.28));
    canvas.drawShadow(Path()..addRRect(outer), const Color(0xFF000000), 6, false);
    // Узор изразцов рассчитан на широкую рамку Нард: на узкой шахматной он
    // превращается в обрезки ромбов по краю. Здесь — основной цвет и кромка.
    final frame = theme.frame.kind == 'tiles'
        ? SurfaceStyle('solid', [theme.frame.colors.first, theme.frame.colors.first], stroke: theme.frame.stroke)
        : theme.frame;
    paintSurface(canvas, outer, frame);
    // Под клетками — материал поля темы: у мрамора и сукна он просвечивает.
    paintSurface(canvas, RRect.fromRectAndRadius(g.inner, Radius.zero), theme.field);
    final tex = theme.textureImage;
    if (tex != null) {
      // Текстурная доска — одной картинкой. При повороте на 180° узор
      // клеток (a1 тёмная) тот же, так что картинку не поворачиваем.
      canvas.drawImageRect(
        tex,
        Rect.fromLTWH(0, 0, tex.width.toDouble(), tex.height.toDouble()),
        g.inner,
        Paint()..filterQuality = FilterQuality.medium,
      );
    } else {
      final light = Paint()..color = theme.squareLight;
      final dark = Paint()..color = theme.squareDark;
      for (var file = 0; file < 8; file++) {
        for (var rank = 0; rank < 8; rank++) {
          final s = Square.fromCoords(File(file), Rank(rank));
          canvas.drawRect(squareRectFix(g.squareRect(s)), (file + rank).isOdd ? light : dark);
        }
      }
    }
    // Тонкая линия по краю поля — граница клеток и рамки.
    canvas.drawRect(
      g.inner,
      Paint()
        ..color = theme.frame.colors.first.withValues(alpha: 0.6)
        ..style = PaintingStyle.stroke
        ..strokeWidth = max(1.0, g.sq * 0.025),
    );
    if (!coordinates) return;
    // Не мельче 10.5 pt: на телефоне клетка ~40 pt, и 0.24 от неё не читается.
    final size = max(10.5, g.sq * 0.24);
    final color = _onFrame();
    for (var i = 0; i < 8; i++) {
      _label(canvas, g.fileLabel(i), String.fromCharCode(97 + i), color, size);
      _label(canvas, g.rankLabel(i), '${i + 1}', color, size);
    }
  }

  /// Клетки рисуются с перекрытием в долю пикселя: без него между ними
  /// просвечивают швы.
  static Rect squareRectFix(Rect r) => r.inflate(0.25);

  /// Цвет подписей на рамке: светлый на тёмной рамке и наоборот.
  Color _onFrame() {
    final f = theme.frame.colors.first;
    return f.computeLuminance() < 0.3
        ? const Color(0xFFFFFFFF).withValues(alpha: 0.74)
        : const Color(0xFF000000).withValues(alpha: 0.66);
  }

  // ---------------------------------------------------------- подсветки

  void _paintMarks(Canvas canvas, BoardGeometry g) {
    final last = scene.lastMove;
    if (last != null) {
      final p = Paint()..color = theme.accent.withValues(alpha: 0.28);
      canvas.drawRect(g.squareRect(last.$1), p);
      canvas.drawRect(g.squareRect(last.$2), p);
    }
    final sel = scene.selected ?? anim.dragFrom;
    if (sel != null) {
      canvas.drawRect(g.squareRect(sel), Paint()..color = theme.accent.withValues(alpha: 0.45));
    }
    final check = scene.check;
    if (check != null) {
      final r = g.squareRect(check);
      canvas.drawRect(
        r,
        Paint()
          ..shader = ui.Gradient.radial(r.center, r.width * 0.62, [
            const Color(0xFFFF3B30).withValues(alpha: 0.85),
            const Color(0xFFFF3B30).withValues(alpha: 0),
          ]),
      );
    }
  }

  // -------------------------------------------------------------- фигуры

  Rect _pieceRect(Offset c, double sq, {double scale = 1}) =>
      Rect.fromCenter(center: c, width: sq * 0.92 * scale, height: sq * 0.92 * scale);

  void _paintPieces(Canvas canvas, BoardGeometry g) {
    final f = scene.flight;
    final flying = f != null && anim.flightT < 1;
    final celebrating = anim.celebrateT != null && !anim.reduceMotion;
    final winner = anim.winner ?? scene.position.outcome?.winner;
    final kind = theme.winFx;
    // Пока фигура летит, её конечная клетка пуста: позиция сцены уже
    // после хода (при отмене — до него, и конечная клетка — откуда ходили).
    final hidden = !flying
        ? const <Square?>{}
        : f.reverse
        ? {f.from, f.rookFrom, if (f.captured != null) f.capturedAt}
        : {f.to, f.rookTo};
    final bt = anim.battleT;
    if (bt != null && f != null && f.captured != null && f.capturedAt != null) {
      paintPiece(
        canvas,
        _pieceRect(g.center(f.capturedAt!), g.sq),
        f.captured!.role,
        f.captured!.color,
        _colors(f.captured!.color),
        opacity: 1 - ((bt - kBattleHit) / 0.2).clamp(0.0, 1.0),
      );
    }
    for (final (sq, piece) in scene.position.board.pieces) {
      if (hidden.contains(sq)) continue;
      if (sq == anim.dragFrom) continue;
      // Короля, которого рисует праздник (падает, коронуется), здесь нет.
      if (celebrating && piece.role == Role.king && winner != null) {
        if (piece.color != winner && BoardEffects.hidesLoserKing(kind)) continue;
        if (piece.color == winner && BoardEffects.drawsWinnerKing(kind)) continue;
      }
      var c = g.center(sq);
      if (celebrating && piece.color == winner) {
        // Волна победы: фигуры подпрыгивают по очереди.
        final t = anim.celebrateT!;
        final delay = (sq.file + (7 - sq.rank)) * 0.035;
        final x = ((t - delay) * 3).clamp(0.0, 1.0);
        c = c.translate(0, -sin(x * pi) * g.sq * 0.28);
      }
      final fade = sq == scene.promotion ? 0.35 : 1.0;
      paintPiece(canvas, _pieceRect(c, g.sq), piece.role, piece.color, _colors(piece.color), opacity: fade);
    }
    // Взятая фигура гаснет, пока ходящая летит к ней; при отмене —
    // проявляется, пока ходящая улетает назад.
    if (flying && f.captured != null && f.capturedAt != null) {
      final t = anim.battlePending ? 0.0 : Curves.easeIn.transform(anim.flightT);
      paintPiece(
        canvas,
        _pieceRect(g.center(f.capturedAt!), g.sq),
        f.captured!.role,
        f.captured!.color,
        _colors(f.captured!.color),
        opacity: (f.reverse ? t : 1 - t).clamp(0.0, 1.0),
      );
    }
  }

  /// Цели выбранной фигуры: точка на пустой клетке, кольцо на клетке со
  /// взятием. Пульсируют, пока игрок думает.
  void _paintTargets(Canvas canvas, BoardGeometry g) {
    final targets = {...scene.targets, ...anim.ghostTargets};
    if (targets.isEmpty) return;
    final a = 0.55 + 0.25 * anim.pulse;
    final dot = Paint()..color = theme.accent.withValues(alpha: a);
    final ring = Paint()
      ..color = theme.accent.withValues(alpha: a)
      ..style = PaintingStyle.stroke
      ..strokeWidth = g.sq * 0.08;
    for (final t in targets) {
      final r = g.squareRect(t);
      if (scene.position.board.pieceAt(t) != null || _isEnPassant(t)) {
        canvas.drawCircle(r.center, g.sq * 0.44, ring);
      } else {
        canvas.drawCircle(r.center, g.sq * 0.15, dot);
      }
    }
  }

  bool _isEnPassant(Square to) {
    final from = scene.selected ?? anim.dragFrom;
    if (from == null) return false;
    final p = scene.position.board.pieceAt(from);
    return p?.role == Role.pawn && from.file != to.file;
  }

  /// Подсказка: стрелка от фигуры к клетке.
  void _paintHint(Canvas canvas, BoardGeometry g) {
    final h = scene.hint;
    if (h == null) return;
    final a = g.center(h.$1);
    final b = g.center(h.$2);
    final v = b - a;
    final len = v.distance;
    if (len == 0) return;
    final dir = v / len;
    final w = g.sq * 0.16;
    final head = g.sq * 0.42;
    final start = a + dir * g.sq * 0.18;
    final tip = b - dir * g.sq * 0.12;
    final base = tip - dir * head;
    final n = Offset(-dir.dy, dir.dx);
    final color = theme.accent.withValues(alpha: 0.82);
    final path = Path()
      ..moveTo(start.dx + n.dx * w / 2, start.dy + n.dy * w / 2)
      ..lineTo(base.dx + n.dx * w / 2, base.dy + n.dy * w / 2)
      ..lineTo(base.dx + n.dx * head * 0.62, base.dy + n.dy * head * 0.62)
      ..lineTo(tip.dx, tip.dy)
      ..lineTo(base.dx - n.dx * head * 0.62, base.dy - n.dy * head * 0.62)
      ..lineTo(base.dx - n.dx * w / 2, base.dy - n.dy * w / 2)
      ..lineTo(start.dx - n.dx * w / 2, start.dy - n.dy * w / 2)
      ..close();
    canvas.drawPath(
      path.shift(Offset(0, g.sq * 0.03)),
      Paint()
        ..color = const Color(0xFF000000).withValues(alpha: 0.25)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, g.sq * 0.04),
    );
    canvas.drawPath(path, Paint()..color = color);
  }

  // --------------------------------------------------------------- полёт

  void _paintFlight(Canvas canvas, BoardGeometry g) {
    final f = scene.flight;
    if (f == null || anim.flightT >= 1) return;
    final t = Curves.easeInOutCubic.transform(anim.flightT);
    // При отмене позиция сцены уже прежняя: фигура стоит на [f.from], а
    // летит с [f.to] обратно.
    final a = g.center(f.reverse ? f.to : f.from);
    final b = g.center(f.reverse ? f.from : f.to);
    final dist = (b - a).distance;
    // Конь прыгает выше, остальные скользят с небольшой дугой.
    final hop = f.piece.role == Role.knight ? 0.45 : 0.12;
    final lift = anim.reduceMotion ? 0.0 : min(g.sq * 1.2, dist * hop);
    final mid = Offset((a.dx + b.dx) / 2, (a.dy + b.dy) / 2) - Offset(0, lift);
    Offset at(double x) => a * (1 - x) * (1 - x) + mid * 2 * x * (1 - x) + b * x * x;
    if (!f.reverse && !anim.reduceMotion) {
      BoardEffects.paintTrail(
        canvas,
        at,
        t,
        theme.trail,
        theme,
        g.sq * 0.38,
        piece: (c) => paintPiece(canvas, _pieceRect(c, g.sq), f.piece.role, f.piece.color, _colors(f.piece.color)),
      );
    }
    if (!f.reverse && !anim.reduceMotion && BoardEffects.teleports(theme.trail)) {
      final colors = _colors(f.piece.color);
      paintPiece(
        canvas,
        _pieceRect(a, g.sq),
        f.piece.role,
        f.piece.color,
        colors,
        opacity: BoardEffects.teleportOpacity(t, atStart: true, kind: theme.trail),
      );
      paintPiece(
        canvas,
        _pieceRect(b, g.sq),
        f.piece.role,
        f.piece.color,
        colors,
        opacity: BoardEffects.teleportOpacity(t, atStart: false, kind: theme.trail),
      );
    } else {
      var scale = 1.0 + 0.1 * sin(t * pi);
      if (t > 0.85) scale = 0.94 + 0.06 * ((t - 0.85) / 0.15);
      paintPiece(
        canvas,
        _pieceRect(at(t), g.sq, scale: scale),
        f.piece.role,
        f.piece.color,
        _colors(f.piece.color),
        lifted: true,
      );
    }
    // Ладья рокировки — по прямой, вместе с королём.
    final rf = f.rookFrom;
    final rt = f.rookTo;
    if (rf != null && rt != null) {
      final ra = g.center(f.reverse ? rt : rf);
      final rb = g.center(f.reverse ? rf : rt);
      final side = f.piece.color;
      paintPiece(canvas, _pieceRect(Offset.lerp(ra, rb, t)!, g.sq), Role.rook, side, _colors(side));
    }
  }

  // ----------------------------------------------------------------- бой

  /// Бой при взятии: над доской сходятся оба в полный рост, росчерк
  /// клинка и сноп искр, защитник падает и тает; потом обычный перелёт.
  void _paintBattle(Canvas canvas, Size size, BoardGeometry g) {
    final t = anim.battleT;
    final f = scene.flight;
    final art = theme.battleArt;
    final captured = f?.captured;
    if (t == null || f == null || captured == null || art == null) return;
    final atk = art.full(f.piece.color, f.piece.role);
    final def = art.full(captured.color, captured.role);
    if (atk == null || def == null) return;
    double seg(double a, double b) => ((t - a) / (b - a)).clamp(0.0, 1.0);
    double lerp(double a, double b, double x) => a + (b - a) * x;
    final b = g.board;
    final fx = theme.fx;
    canvas
      ..save()
      ..clipRect(Offset.zero & size);
    canvas.drawRect(
      b,
      Paint()..color = const Color(0xFF080A14).withValues(alpha: 0.62 * seg(0, 0.15) * (1 - seg(0.85, 1))),
    );
    final sz = b.shortestSide * 0.58;
    final u = sz / 140;
    final base = b.center.dy + sz * 0.42;
    final inn = Curves.easeOutCubic.transform(seg(0, 0.28));
    var ax = lerp(b.left - sz, b.center.dx - sz * 0.92, inn);
    final dx = lerp(b.right, b.center.dx - sz * 0.08, inn);
    const hit = kBattleHit;
    if (t > 0.28 && t < hit) ax += sin(seg(0.28, hit) * pi) * sz * 0.3;
    // Защитник валится и тает.
    final fall = seg(hit + 0.04, hit + 0.35);
    _battler(
      canvas,
      def,
      Offset(dx + sz / 2 + fall * sz * 0.1, base),
      sz,
      angle: fall * 1.3,
      opacity: 1 - seg(hit + 0.25, hit + 0.45),
    );
    // Атакующий в конце уменьшается и гаснет — фигура уже стоит на клетке.
    final w = Curves.easeIn.transform(seg(0.75, 1));
    _battler(canvas, atk, Offset(ax + sz / 2, base), sz * (1 - w * 0.5), opacity: 1 - w);
    // Росчерк клинка.
    final c = Offset(dx + sz * 0.55, base - sz * 0.5);
    final k = seg(hit - 0.03, hit + 0.2);
    if (k > 0 && k < 1) {
      final grow = Curves.easeOut.transform((k * 4).clamp(0.0, 1.0));
      canvas.drawArc(
        Rect.fromCircle(center: c - Offset(sz * 0.55, sz * 0.55), radius: sz * 0.95),
        0.15,
        1.25 * grow,
        false,
        Paint()
          ..color = const Color(0xFFFFFBE8).withValues(alpha: 1 - k)
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = (7 * (1 - k) + 1) * u,
      );
      for (var j = 0; j < 3; j++) {
        paintSprite(
          canvas,
          fx?['slash_03'],
          c,
          sz * 1.9,
          j == 0 ? const Color(0xFFFFF6D0) : const Color(0xFFFFB347),
          alpha: ((1 - k) * 1.2).clamp(0.0, 1.0),
          angle: -0.75 + k * 0.2,
        );
      }
      paintSprite(canvas, fx?['scratch_01'], c, sz * 1.2, const Color(0xFFFFFFFF), alpha: 1 - k, angle: 0.4);
    }
    // Сноп искр.
    final s = seg(hit, hit + 0.3);
    if (s > 0 && s < 1) {
      paintSprite(
        canvas,
        fx?['star_08'],
        c,
        lerp(40, 150, Curves.easeOutCubic.transform(s)) * u,
        const Color(0xFFFFE2A0),
        alpha: 1 - s,
      );
      final rnd = Random(11);
      for (var i = 0; i < 14; i++) {
        final a = -pi * 0.9 + rnd.nextDouble() * pi * 1.2;
        final r = Curves.easeOutCubic.transform(s) * (50 + rnd.nextDouble() * 60) * u;
        paintSprite(
          canvas,
          fx?['star_04'],
          c + Offset(cos(a) * r, sin(a) * r + s * s * 30 * u),
          14 * u,
          const Color(0xFFFFCF70),
          alpha: 1 - s,
        );
      }
    }
    canvas.restore();
  }

  /// Боец в полный рост: [foot] — середина низа, [angle] — наклон вокруг неё.
  void _battler(Canvas canvas, ui.Image image, Offset foot, double size, {double angle = 0, double opacity = 1}) {
    if (opacity <= 0) return;
    canvas
      ..save()
      ..translate(foot.dx, foot.dy)
      ..rotate(angle);
    canvas.drawImageRect(
      image,
      Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
      Rect.fromLTWH(-size / 2, -size, size, size),
      Paint()
        ..filterQuality = FilterQuality.medium
        ..color = Color.fromRGBO(255, 255, 255, opacity),
    );
    canvas.restore();
  }

  void _paintDrag(Canvas canvas, BoardGeometry g) {
    final d = anim.drag;
    final from = anim.dragFrom;
    if (d == null || from == null) return;
    final piece = scene.position.board.pieceAt(from);
    if (piece == null) return;
    // Клетка под пальцем — рамкой, чтобы было видно, куда встанет фигура.
    final over = g.hit(d);
    if (over != null && (anim.dragAssist != 'lift' || anim.dragMouse)) {
      canvas.drawRect(
        g.squareRect(over).deflate(g.sq * 0.04),
        Paint()
          ..color = theme.accent.withValues(alpha: 0.9)
          ..style = PaintingStyle.stroke
          ..strokeWidth = g.sq * 0.06,
      );
    }
    if (anim.dragMouse) {
      // Мышь не закрывает доску: фигура обычного размера прямо под курсором.
      paintPiece(canvas, _pieceRect(d, g.sq), piece.role, piece.color, _colors(piece.color), lifted: true);
      return;
    }
    if (anim.dragAssist == 'lift') {
      // «Над пальцем», как на lichess: под пальцем — большой полупрозрачный
      // круг в две клетки (виден из-под пальца), фигура вдвое крупнее и выше
      // пальца, но не за верхний край поля.
      if (over != null) {
        final shade = BoardEffects.lightBoard(theme) ? const Color(0x33000000) : const Color(0x33FFFFFF);
        canvas.drawCircle(g.squareRect(over).center, g.sq, Paint()..color = shade);
      }
      // Центр фигуры — на 1,6 клетки выше пальца: низ фигуры не прячется под ним.
      final c = Offset(d.dx, max(d.dy - g.sq * 1.6, g.inner.top + g.sq * 0.92));
      paintPiece(canvas, _pieceRect(c, g.sq, scale: 2), piece.role, piece.color, _colors(piece.color), lifted: true);
      return;
    }
    // Фигура над пальцем, а не под ним: иначе её закрывает сам палец.
    final c = d.translate(0, -g.sq * 0.35);
    paintPiece(canvas, _pieceRect(c, g.sq, scale: 1.18), piece.role, piece.color, _colors(piece.color), lifted: true);
  }

  /// Лупа: круг над пальцем, в нём крупнее — клетка под пальцем и фигура,
  /// уже стоящая на ней, внизу — имя клетки. У верхнего края доски лупе
  /// места нет — она уходит вбок, от середины доски.
  void _paintLoupe(Canvas canvas, Size size, BoardGeometry g) {
    final d = anim.drag;
    final from = anim.dragFrom;
    if (anim.dragAssist != 'loupe' || anim.dragMouse || d == null || from == null) return;
    final over = g.hit(d);
    final piece = scene.position.board.pieceAt(from);
    if (over == null || piece == null) return;
    final r = g.sq * 1.3;
    const zoom = 1.45;
    var c = Offset(d.dx, d.dy - g.sq * 2.3);
    if (c.dy - r < g.board.top) {
      final side = d.dx > g.board.center.dx ? -1.0 : 1.0;
      c = Offset(d.dx + side * g.sq * 2.4, d.dy + g.sq * 0.2);
    }
    c = Offset(c.dx.clamp(g.board.left + r, g.board.right - r), c.dy.clamp(g.board.top + r, g.board.bottom - r));
    final target = g.center(over);
    final circle = Rect.fromCircle(center: c, radius: r);
    canvas.drawCircle(
      c.translate(0, g.sq * 0.08),
      r,
      Paint()
        ..color = const Color(0x66000000)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, g.sq * 0.18),
    );
    canvas
      ..save()
      ..clipPath(Path()..addOval(circle))
      ..translate(c.dx, c.dy)
      ..scale(zoom)
      ..translate(-target.dx, -target.dy);
    _paintBoard(canvas, g);
    _paintMarks(canvas, g);
    _paintPieces(canvas, g);
    _paintTargets(canvas, g);
    canvas.drawRect(
      g.squareRect(over).deflate(g.sq * 0.03),
      Paint()
        ..color = theme.accent
        ..style = PaintingStyle.stroke
        ..strokeWidth = g.sq * 0.06,
    );
    paintPiece(canvas, _pieceRect(target, g.sq), piece.role, piece.color, _colors(piece.color));
    canvas.restore();
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..color = theme.accent
        ..style = PaintingStyle.stroke
        ..strokeWidth = g.sq * 0.07,
    );
    // Имя клетки — плашкой внизу лупы.
    final name = '${'abcdefgh'[over.file]}${over.rank + 1}';
    final tp = TextPainter(
      text: TextSpan(
        text: name,
        style: TextStyle(
          fontFamily: 'Onest',
          color: const Color(0xFFFFFFFF),
          fontSize: g.sq * 0.3,
          fontWeight: FontWeight.w800,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final pill = Rect.fromCenter(
      center: c.translate(0, r - g.sq * 0.34),
      width: tp.width + g.sq * 0.36,
      height: tp.height + g.sq * 0.08,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(pill, Radius.circular(pill.height / 2)),
      Paint()..color = const Color(0xE6141A2C),
    );
    tp.paint(canvas, pill.center - Offset(tp.width / 2, tp.height / 2));
  }

  void _paintWin(Canvas canvas, Size size, BoardGeometry g) {
    final t = anim.celebrateT;
    if (t == null || anim.reduceMotion) return;
    final winner = anim.winner ?? scene.position.outcome?.winner;
    final board = scene.position.board;
    Rect? king(Side? side) {
      if (side == null) return null;
      final sq = board.kingOf(side);
      return sq == null ? null : _pieceRect(g.center(sq), g.sq);
    }

    BoardEffects.paintWin(
      canvas,
      size,
      t,
      theme.winFx,
      theme,
      g.sq,
      stage: WinStage(winner: winner, winnerKing: king(winner), loserKing: king(winner?.opposite)),
    );
  }

  void _label(Canvas canvas, Offset c, String text, Color color, double size) {
    final key = (text, color, size);
    var tp = _labels.get(key);
    if (tp == null) {
      tp = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(color: color, fontSize: size, fontWeight: FontWeight.w700, fontFamily: 'Onest'),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      _labels.put(key, tp);
    }
    tp.paint(canvas, c - Offset(tp.width / 2, tp.height / 2));
  }

  // ------------------------------------------- материалы (общие с Нардами)

  static void paintSurface(Canvas canvas, RRect r, SurfaceStyle s) {
    final rect = r.outerRect;
    final c = s.colors;
    switch (s.kind) {
      case 'tiles':
        canvas.drawRRect(r, Paint()..color = c.first);
        canvas.save();
        canvas.clipRRect(r);
        final cell = rect.shortestSide / 5;
        final p = Paint()..color = c.length > 1 ? c[1] : c.first;
        for (var y = rect.top; y < rect.bottom; y += cell) {
          for (var x = rect.left; x < rect.right; x += cell) {
            final m = Offset(x + cell / 2, y + cell / 2);
            final d = Path()
              ..moveTo(m.dx, m.dy - cell * 0.32)
              ..lineTo(m.dx + cell * 0.32, m.dy)
              ..lineTo(m.dx, m.dy + cell * 0.32)
              ..lineTo(m.dx - cell * 0.32, m.dy)
              ..close();
            canvas.drawPath(d, p);
          }
        }
        canvas.restore();
        if (s.stroke != null) {
          canvas.drawRRect(
            r.deflate(1),
            Paint()
              ..color = s.stroke!
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2,
          );
        }
      case 'wood':
        canvas.drawRRect(
          r,
          Paint()
            ..shader = ui.Gradient.linear(
              rect.topLeft,
              rect.bottomRight,
              [c.first, if (c.length > 1) c[1] else c.first, c.last],
              const [0, 0.55, 1],
            ),
        );
        canvas.save();
        canvas.clipRRect(r);
        final grain = Paint()
          ..color = const Color(0xFF000000).withValues(alpha: 0.10)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2;
        final rnd = Random(7);
        for (var i = 0; i < 26; i++) {
          final x0 = rect.left + rect.width * i / 26;
          final path = Path()..moveTo(x0, rect.top);
          final amp = 2 + rnd.nextDouble() * 4;
          for (var y = rect.top; y <= rect.bottom; y += 12) {
            path.lineTo(x0 + sin(y / (18 + i % 5 * 4)) * amp, y);
          }
          canvas.drawPath(path, grain);
        }
        canvas.restore();
      case 'stripes':
        canvas.drawRRect(r, Paint()..color = c.first);
        canvas.save();
        canvas.clipRRect(r);
        final p = Paint()..color = c.length > 1 ? c[1] : c.first;
        final w = rect.width / 18;
        for (var i = 1; i < 18; i += 2) {
          canvas.drawRect(Rect.fromLTWH(rect.left + i * w, rect.top, w * 0.5, rect.height), p);
        }
        canvas.restore();
      case 'marble':
        canvas.drawRRect(
          r,
          Paint()
            ..shader = ui.Gradient.linear(rect.topLeft, rect.bottomRight, [c.first, c.length > 1 ? c[1] : c.first]),
        );
        canvas.save();
        canvas.clipRRect(r);
        final vein = Paint()
          ..color = (c.length > 1 ? c[1] : c.first).withValues(alpha: 0.55)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1;
        final rnd = Random(3);
        for (var i = 0; i < 9; i++) {
          final path = Path()..moveTo(rect.left + rnd.nextDouble() * rect.width, rect.top);
          var x = path.getBounds().left;
          for (var y = rect.top; y <= rect.bottom; y += 20) {
            x += (rnd.nextDouble() - 0.5) * 22;
            path.lineTo(x, y);
          }
          canvas.drawPath(path, vein);
        }
        canvas.restore();
        if (s.stroke != null) {
          canvas.drawRRect(
            r.deflate(1.5),
            Paint()
              ..color = s.stroke!
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2,
          );
        }
      case 'speckle':
        // Песок, сукно: мелкая крапинка поверх основы.
        canvas.drawRRect(r, Paint()..color = c.first);
        canvas.save();
        canvas.clipRRect(r);
        final rnd = Random(11);
        final n = min(1600, (rect.width * rect.height / 55).round());
        final dots = [for (final col in c.skip(1)) Paint()..color = col.withValues(alpha: col.a * 0.55)];
        if (dots.isNotEmpty) {
          for (var i = 0; i < n; i++) {
            canvas.drawCircle(
              Offset(rect.left + rnd.nextDouble() * rect.width, rect.top + rnd.nextDouble() * rect.height),
              0.6 + rnd.nextDouble() * 0.9,
              dots[i % dots.length],
            );
          }
        }
        canvas.restore();
        if (s.stroke != null) {
          canvas.drawRRect(
            r.deflate(1.5),
            Paint()
              ..color = s.stroke!
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2,
          );
        }
      case 'neon':
        // Тёмное стекло, сетка и светящаяся кромка.
        canvas.drawRRect(r, Paint()..color = c.first);
        final line = c.length > 1 ? c[1] : c.first;
        canvas.save();
        canvas.clipRRect(r);
        final grid = Paint()
          ..color = line.withValues(alpha: 0.10)
          ..strokeWidth = 1;
        final step = rect.shortestSide / 9;
        for (var x = rect.left + step; x < rect.right; x += step) {
          canvas.drawLine(Offset(x, rect.top), Offset(x, rect.bottom), grid);
        }
        for (var y = rect.top + step; y < rect.bottom; y += step) {
          canvas.drawLine(Offset(rect.left, y), Offset(rect.right, y), grid);
        }
        canvas.restore();
        final edge = s.stroke ?? line;
        canvas.drawRRect(
          r.deflate(1.5),
          Paint()
            ..color = edge.withValues(alpha: 0.55)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 5
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
        );
        canvas.drawRRect(
          r.deflate(1.5),
          Paint()
            ..color = edge
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5,
        );
      default:
        canvas.drawRRect(
          r,
          Paint()
            ..shader = ui.Gradient.linear(rect.topCenter, rect.bottomCenter, [c.first, c.length > 1 ? c[1] : c.first]),
        );
    }
  }

  static void paintChecker(
    Canvas canvas,
    Offset c,
    double r,
    CheckerStyle s, {
    bool lifted = false,
    double opacity = 1,
  }) {
    if (s.kind == 'neon') {
      canvas.drawCircle(
        c,
        r * 1.05,
        Paint()
          ..color = s.rim.withValues(alpha: 0.55 * opacity)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.35),
      );
    }
    final shadow = Paint()
      ..color = const Color(0xFF000000).withValues(alpha: (lifted ? 0.45 : 0.3) * opacity)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, lifted ? r * 0.35 : r * 0.18);
    canvas.drawCircle(c.translate(r * 0.08, r * (lifted ? 0.28 : 0.14)), r * 0.98, shadow);
    final colors = s.colors.length > 1 ? s.colors : [s.colors.first, s.colors.first];
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = ui.Gradient.radial(c.translate(-r * 0.35, -r * 0.4), r * 1.5, [
          for (final col in colors) col.withValues(alpha: col.a * opacity),
        ]),
    );
    final rim = Paint()
      ..color = s.rim.withValues(alpha: s.rim.a * opacity)
      ..style = PaintingStyle.stroke
      ..strokeWidth = max(1.0, r * 0.1);
    canvas.drawCircle(c, r - rim.strokeWidth / 2, rim);
    for (var k = 0; k < s.rings; k++) {
      canvas.drawCircle(
        c,
        r * (0.62 - k * 0.2),
        Paint()
          ..color = s.rim.withValues(alpha: 0.45 * opacity)
          ..style = PaintingStyle.stroke
          ..strokeWidth = max(0.8, r * 0.05),
      );
    }
    if (s.kind == 'pearl' || s.kind == 'glaze' || s.kind == 'amber') {
      canvas.drawOval(
        Rect.fromCenter(center: c.translate(-r * 0.28, -r * 0.34), width: r * 0.7, height: r * 0.38),
        Paint()..color = const Color(0xFFFFFFFF).withValues(alpha: 0.35 * opacity),
      );
    }
  }

  static void paintDie(Canvas canvas, Rect r, int value, DiceStyle s, {double opacity = 1}) {
    final rr = RRect.fromRectAndRadius(r, Radius.circular(r.width * (s.square ? 0.07 : 0.2)));
    canvas.drawRRect(
      rr.shift(Offset(r.width * 0.04, r.width * 0.07)),
      Paint()
        ..color = const Color(0xFF000000).withValues(alpha: 0.28 * opacity)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, r.width * 0.07),
    );
    final face2 = s.face2;
    canvas.drawRRect(
      rr,
      face2 == null
          ? (Paint()..color = s.face.withValues(alpha: s.faceOpacity * opacity))
          : (Paint()
              ..shader = ui.Gradient.linear(r.topLeft, r.bottomRight, [
                s.face.withValues(alpha: s.faceOpacity * opacity),
                face2.withValues(alpha: s.faceOpacity * opacity),
              ])),
    );
    if (s.gloss) {
      canvas.save();
      canvas.clipRRect(rr);
      canvas.drawOval(
        Rect.fromLTWH(r.left - r.width * 0.1, r.top - r.height * 0.35, r.width * 0.9, r.height * 0.7),
        Paint()..color = const Color(0xFFFFFFFF).withValues(alpha: 0.22 * opacity),
      );
      canvas.restore();
    }
    canvas.drawRRect(
      rr,
      Paint()
        ..color = s.edge.withValues(alpha: opacity)
        ..style = PaintingStyle.stroke
        ..strokeWidth = max(1.0, r.width * 0.04),
    );
    final pip = r.width * 0.095;
    final q = r.width * 0.26;
    final c = r.center;
    final pts = <Offset>[
      if (value.isOdd) c,
      if (value >= 2) ...[c + Offset(-q, -q), c + Offset(q, q)],
      if (value >= 4) ...[c + Offset(q, -q), c + Offset(-q, q)],
      if (value == 6) ...[c + Offset(-q, 0), c + Offset(q, 0)],
    ];
    for (final p in pts) {
      final alt = s.pipAlt != null && p == c;
      final paint = Paint()..color = (alt ? s.pipAlt! : s.pip).withValues(alpha: opacity);
      if (s.square) {
        canvas.drawRect(Rect.fromCenter(center: p, width: pip * 2, height: pip * 2), paint);
      } else {
        canvas.drawCircle(p, pip, paint);
      }
    }
  }

  @override
  bool shouldRepaint(BoardPainter oldDelegate) =>
      oldDelegate.scene != scene ||
      oldDelegate.theme != theme ||
      oldDelegate.anim != anim ||
      oldDelegate.coordinates != coordinates ||
      oldDelegate.devicePixelRatio != devicePixelRatio;
}

/// Несколько последних фонов доски (партия, мини-доска на главной, превью).
/// Вытесненные картинки освобождаются сразу.
/// Готовые картинки фона доски: до 4 сочетаний размера и темы.
final _backgrounds = _Lru<ui.Image>(4, (i) => i.dispose());

/// Промах по кэшу фона для того же вида доски, но другого размера, чаще
/// чем раз в [_resizeWindow], — это ресайз окна, а не новая доска.
const _resizeWindow = Duration(milliseconds: 250);
Object? _lastMissLook;
DateTime _lastMissAt = DateTime.fromMillisecondsSinceEpoch(0);

/// Часы окна ресайза. В приложении — настенные; тесты подставляют свои
/// (время теста), чтобы выбор между кэшем и прямой отрисовкой не зависел от
/// скорости машины.
@visibleForTesting
DateTime Function() debugBoardClock = DateTime.now;

bool _resizing(Object look) {
  final now = debugBoardClock();
  final resizing = look == _lastMissLook && now.difference(_lastMissAt) < _resizeWindow;
  _lastMissLook = look;
  _lastMissAt = now;
  return resizing;
}

/// Сколько фонов сейчас в кэше — для тестов на утечки при ресайзе.
@visibleForTesting
int get debugBackgroundCacheLength => _backgrounds.length;

/// Забыть время последнего промаха: тест начинает «с чистого окна».
@visibleForTesting
void debugResetBackgroundCache() {
  _lastMissLook = null;
  _backgrounds.clear();
}

/// Раскладки подписей (числа на стопках, кубики): одинаковый текст не
/// раскладывается заново каждый кадр.
final _labels = _Lru<TextPainter>(48, (t) => t.dispose());

final class _Lru<V> {
  _Lru(this._max, this._release);

  final int _max;
  final void Function(V) _release;
  final _items = <Object, V>{};

  int get length => _items.length;

  void clear() {
    _items.values.forEach(_release);
    _items.clear();
  }

  V? get(Object key) {
    final v = _items.remove(key);
    if (v != null) _items[key] = v; // свежий — в конец
    return v;
  }

  void put(Object key, V value) {
    final old = _items.remove(key);
    if (old != null) _release(old);
    _items[key] = value;
    while (_items.length > _max) {
      final oldest = _items.keys.first;
      _release(_items.remove(oldest) as V);
    }
  }
}
