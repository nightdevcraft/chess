import 'dart:async';
import 'dart:math';
import 'package:chess/features/board/board_effects.dart';
import 'package:chess/features/board/board_geometry.dart';
import 'package:chess/features/board/board_painter.dart';
import 'package:chess/features/board/board_scene.dart';
import 'package:chess/features/board/board_theme.dart';
import 'package:chess_engine/chess_engine.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

typedef PreviewTargets = Set<Square> Function(Square from);

/// Доска: рисует сцену и превращает жесты в события. Сама ничего не решает —
/// что можно, а что нельзя, знает контроллер партии.
class BoardView extends StatefulWidget {
  const BoardView({
    super.key,
    required this.scene,
    required this.theme,
    this.onTapSquare,
    this.onDrop,
    this.preview,
    this.onFlightLanded,
    this.celebrate = false,
    this.winner,
    this.battle = false,
    this.onBattleHit,
    this.reduceMotion = false,
    this.interactive = true,
    this.coordinates = true,
    this.dragAssist = 'off',
  });

  final BoardScene scene;
  final BoardTheme theme;
  final ValueChanged<Square>? onTapSquare;

  /// Перетаскивание: откуда и куда. `true` — ход принят.
  final bool Function(Square from, Square to)? onDrop;
  final PreviewTargets? preview;

  /// Фигура приземлилась — повод для щелчка и вибрации.
  final ValueChanged<Flight>? onFlightLanded;
  final bool celebrate;

  /// Победитель — для праздника (кто падает, кого коронуют). `null` — по
  /// позиции (мат).
  final Side? winner;

  /// Бой при взятии: у армии персонажей перед перелётом — схватка над
  /// доской ([BoardEffects]-подобный кадр рисует художник доски).
  final bool battle;

  /// Момент удара в бою — повод для звука армии.
  final VoidCallback? onBattleHit;
  final bool reduceMotion;
  final bool interactive;
  final bool coordinates;

  /// Подсказка при перетаскивании: `loupe`, `lift` или `off`.
  final String dragAssist;

  @override
  State<BoardView> createState() => _BoardViewState();
}

class _BoardViewState extends State<BoardView> with TickerProviderStateMixin {
  late final AnimationController _flight = AnimationController(vsync: this, value: 1)
    ..addStatusListener(_onFlightStatus);
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );
  late final AnimationController _celebrate = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  );

  /// Бой при взятии; перелёт ждёт его конца.
  late final AnimationController _battle = AnimationController(vsync: this, duration: kBattleDuration)
    ..addStatusListener(_onBattleStatus)
    ..addListener(_onBattleTick);

  /// Удар уже прозвучал в этом бою.
  bool _hitPlayed = false;

  void _onBattleTick() {
    if (!_hitPlayed && _battle.value >= kBattleHit) {
      _hitPlayed = true;
      widget.onBattleHit?.call();
    }
  }

  late final Listenable _ticks = Listenable.merge([_flight, _pulse, _celebrate, _battle]);

  Offset? _drag;
  Square? _dragFrom;
  Set<Square> _ghostTargets = const {};

  /// Размер, под который взята фигура в руке.
  Size? _dragSize;

  /// Тащат мышью (macOS): фигура под курсором, без подъёма и увеличения.
  bool _dragMouse = false;

  @override
  void initState() {
    super.initState();
    _syncPulse();
  }

  void _syncPulse() {
    final need = widget.scene.targets.isNotEmpty || _ghostTargets.isNotEmpty;
    if (need && !widget.reduceMotion) {
      if (!_pulse.isAnimating) _pulse.repeat(reverse: true);
    } else {
      _pulse.stop();
    }
  }

  /// Бой после хода: фигура встала на клетку, потом схватка, и только
  /// после неё ход считается завершённым (звук, ответ соперника).
  bool _battleNext = false;

  void _onBattleStatus(AnimationStatus s) {
    if (s == AnimationStatus.completed) {
      final f = widget.scene.flight;
      if (f != null) widget.onFlightLanded?.call(f);
    }
  }

  /// Бой — у армии персонажей при взятии, кроме проходного «пешка бьёт
  /// пешку»: таких разменов в партии больше всего.
  bool _fights(Flight f) =>
      battleFollows(f, battle: widget.battle, reduceMotion: widget.reduceMotion, theme: widget.theme);

  void _onFlightStatus(AnimationStatus s) {
    if (s == AnimationStatus.completed) {
      final f = widget.scene.flight;
      if (f == null) return;
      if (_battleNext) {
        _battleNext = false;
        _hitPlayed = false;
        _battle.forward(from: 0);
        return;
      }
      widget.onFlightLanded?.call(f);
    }
  }

  @override
  void didUpdateWidget(BoardView old) {
    super.didUpdateWidget(old);
    final f = widget.scene.flight;
    if (f != null && f.id != old.scene.flight?.id) {
      if (f.duration <= Duration.zero) {
        // Если контроллер ещё не стоял в конце, `value = 1` сам вызовет
        // посадку через статус — второй звук не нужен.
        // Ход перетаскиванием — без перелёта, но бой после него тот же.
        final landed = _flight.status == AnimationStatus.completed;
        final fight = _fights(f);
        _battle.reset();
        _battleNext = fight;
        _flight.value = 1;
        if (landed) {
          if (fight) {
            _battleNext = false;
            _hitPlayed = false;
            _battle.forward(from: 0);
          } else {
            widget.onFlightLanded?.call(f);
          }
        }
      } else if (_fights(f)) {
        _battle.reset();
        _battleNext = true;
        _flight.duration = f.duration;
        _flight.forward(from: 0);
      } else {
        _battleNext = false;
        _battle.reset();
        _flight.duration = f.duration;
        _flight.forward(from: 0);
      }
    }
    if (widget.celebrate && !old.celebrate) {
      _celebrate.duration = BoardEffects.winDuration(widget.theme.winFx);
      _celebrate.forward(from: 0);
    } else if (!widget.celebrate && old.celebrate) {
      _celebrate.reset();
    }
    _syncPulse();
  }

  @override
  void dispose() {
    _pressTimer?.cancel();
    _flight.dispose();
    _pulse.dispose();
    _celebrate.dispose();
    _battle.dispose();
    super.dispose();
  }

  BoardGeometry _geometry(Size size) => BoardGeometry(size, viewer: widget.scene.viewer);

  /// Касание во время боя досматривает его сразу: удар звучит, ход
  /// завершается.
  bool _skipBattle() {
    if (!_battle.isAnimating) return false;
    _battle.value = 1;
    return true;
  }

  void _onTapUp(TapUpDetails d, Size size) {
    if (_skipBattle()) return;
    if (!widget.interactive) return;
    final sq = _geometry(size).hit(d.localPosition);
    if (sq != null) widget.onTapSquare?.call(sq);
  }

  void _startDrag(Offset p, Size size) {
    if (!widget.interactive) return;
    final sq = _geometry(size).hit(p);
    if (sq == null || !widget.scene.movable.contains(sq)) return;
    setState(() {
      _dragFrom = sq;
      _drag = p;
      _dragSize = size;
      _ghostTargets = widget.preview?.call(sq) ?? const {};
    });
    _syncPulse();
  }

  /// Палец лёг на свою фигуру: она сразу поднимается над пальцем, ещё до
  /// движения. Не повёл палец (просто нажатие) — фигура опускается на место
  /// в [_cancelPress], а нажатие работает как выбор фигуры.
  ///
  /// Короткое нажатие (выбор фигуры) длится 50–100 мс: чтобы фигура не
  /// мигала, она поднимается, только если палец держат дольше [_pressLift].
  /// Повёл палец раньше — поднимется сразу, в начале перетаскивания.
  void _press(PointerDownEvent e, Size size) {
    if (e.kind == PointerDeviceKind.mouse || _dragFrom != null) return;
    _pressTimer?.cancel();
    final p = e.localPosition;
    _pressTimer = Timer(_pressLift, () {
      if (!mounted || _dragFrom != null) return;
      _dragMouse = false;
      _startDrag(p, size);
      if (_dragFrom != null) setState(() => _drag = _clampToBoard(p, size));
    });
  }

  static const _pressLift = Duration(milliseconds: 110);
  Timer? _pressTimer;

  void _cancelPress() {
    _pressTimer?.cancel();
    if (_panning || _dragFrom == null) return;
    setState(() {
      _dragFrom = null;
      _drag = null;
      _ghostTargets = const {};
    });
    _syncPulse();
  }

  /// Идёт перетаскивание (жест уже признан «тащить», а не «нажать»).
  bool _panning = false;

  void _moveDrag(Offset p) {
    final size = _dragSize;
    if (_dragFrom == null || size == null) return;
    setState(() => _drag = _clampToBoard(p, size));
  }

  /// Фигура в руке не выходит за поле: палец ушёл за край — она упирается в
  /// рамку и дальше скользит вдоль неё, по одной оси.
  ///
  /// Фигура рисуется выше пальца (обычно — на 0,35 клетки), поэтому и
  /// пределы для пальца сдвинуты на столько же: тогда сама фигура
  /// останавливается одинаково у верхнего и у нижнего края. В режиме «Над
  /// пальцем» фигура выше на целую клетку — палец ходит по всему полю, а
  /// фигуру у верхнего края придерживает художник доски.
  Offset _clampToBoard(Offset p, Size size) {
    final g = _geometry(size);
    final r = g.inner.deflate(g.sq * 0.46);
    final lift = widget.dragAssist == 'lift' || _dragMouse ? 0.0 : g.sq * 0.35;
    final top = r.top + lift;
    final bottom = min(r.bottom + lift, g.inner.bottom - 1);
    return Offset(p.dx.clamp(r.left, r.right), p.dy.clamp(top, bottom));
  }

  void _endDrag(Size size) {
    final from = _dragFrom;
    final p = _drag;
    setState(() {
      _dragFrom = null;
      _drag = null;
      _ghostTargets = const {};
    });
    _syncPulse();
    if (from == null || p == null) return;
    final to = _geometry(size).hit(p);
    if (to == null) return;
    if (to == from) {
      // Взял и положил на место — это выбор фигуры, как нажатие.
      widget.onTapSquare?.call(from);
      return;
    }
    widget.onDrop?.call(from, to);
  }

  /// Доска поменяла размер, пока фигура в руке (сложили устройство,
  /// повернули планшет): палец теперь над другой клеткой — жест отменяется.
  /// Вызывается из сборки, поэтому без `setState`.
  void _dropStaleDrag(Size size) {
    if (_dragFrom == null || _dragSize == size) return;
    _dragFrom = null;
    _drag = null;
    _dragSize = null;
    _ghostTargets = const {};
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final size = c.biggest;
        _dropStaleDrag(size);
        final dpr = MediaQuery.maybeDevicePixelRatioOf(context) ?? 0;
        return Listener(
          onPointerDown: (e) => _press(e, size),
          onPointerUp: (_) => _cancelPress(),
          onPointerCancel: (_) => _cancelPress(),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            dragStartBehavior: DragStartBehavior.down,
            onTapUp: (d) => _onTapUp(d, size),
            onPanStart: (d) {
              _pressTimer?.cancel();
              _panning = true;
              _dragMouse = d.kind == PointerDeviceKind.mouse;
              // Касанием фигура уже поднята в [_press]; мышью — поднимаем здесь.
              if (_dragFrom == null) _startDrag(d.localPosition, size);
              _moveDrag(d.localPosition);
            },
            onPanUpdate: (d) => _moveDrag(d.localPosition),
            onPanEnd: (_) {
              _panning = false;
              _endDrag(size);
            },
            // Жест оказался нажатием, а не перетаскиванием.
            onPanCancel: _cancelPress,
            child: RepaintBoundary(
              child: AnimatedBuilder(
                animation: _ticks,
                builder: (context, _) => CustomPaint(
                  size: size,
                  isComplex: true,
                  painter: BoardPainter(
                    scene: widget.scene,
                    theme: widget.theme,
                    coordinates: widget.coordinates,
                    anim: BoardAnim(
                      flightT: _flight.value,
                      pulse: _pulse.value,
                      drag: _drag,
                      dragFrom: _dragFrom,
                      // После праздника кадр остаётся последним: упавший
                      // король так и лежит, пока партия не сменится.
                      celebrateT: widget.celebrate && _celebrate.value > 0 ? _celebrate.value : null,
                      winner: widget.winner,
                      battleT: _battle.isAnimating ? _battle.value : null,
                      battlePending: _battleNext && _flight.isAnimating,
                      reduceMotion: widget.reduceMotion,
                      ghostTargets: _ghostTargets,
                      dragAssist: widget.dragAssist,
                      dragMouse: _dragMouse,
                    ),
                    devicePixelRatio: dpr,
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Будет ли бой после этого хода. Контроллеру партии — чтобы ответ
/// соперника подождал конца схватки ([kBattleDuration]).
bool battleFollows(Flight f, {required bool battle, required bool reduceMotion, required BoardTheme theme}) =>
    battle &&
    !reduceMotion &&
    !f.reverse &&
    f.captured != null &&
    !(f.piece.role == Role.pawn && f.captured!.role == Role.pawn) &&
    (theme.battleArt?.hasBusts ?? false);
