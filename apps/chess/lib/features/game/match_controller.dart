import 'dart:async';
import 'dart:math';

import 'package:chess/features/board/board_scene.dart';
import 'package:chess/features/game/match_state.dart';
import 'package:chess_engine/chess_engine.dart';
import 'package:flutter/foundation.dart';

/// Выбор хода ИИ. В приложении — Stockfish (`EngineService.choose`), в
/// тестах — подстановка.
typedef BotChooser = Future<NormalMove> Function(ChessGame game, BotLevel level);

/// Лучший ход для подсказки; `null` — нет.
typedef HintChooser = Future<NormalMove?> Function(ChessGame game);

typedef Waiter = Future<void> Function(Duration duration);

/// Бот без движка: запасной ход. По умолчанию — чтобы контроллер работал
/// и без Stockfish (тесты, превью).
Future<NormalMove> quickBot(ChessGame game, BotLevel level) async => quickMove(game);
Future<NormalMove?> quickHint(ChessGame game) async => game.isOver ? null : quickMove(game);

/// Версия формата сохранения партии. Меняется вместе с форматом; старые
/// версии при чтении поддерживаются, новее текущей — нет.
const int kMatchSaveVersion = 1;

/// Сводка времени раздумий для метрики: `ai_ms_avg`, `ai_ms_med`,
/// `ai_ms_max`, `ai_moves`.
Map<String, Object> aiThinkStats(List<int> ms) {
  final sorted = [...ms]..sort();
  final sum = sorted.fold(0, (a, b) => a + b);
  return {
    'ai_moves': sorted.length,
    'ai_ms_avg': sum ~/ sorted.length,
    'ai_ms_med': sorted[sorted.length ~/ 2],
    'ai_ms_max': sorted.last,
  };
}

/// Куда уходят ошибки цепочки хода. Тесты подменяют, чтобы проверить, что
/// ошибка замечена, а партия идёт дальше.
@visibleForTesting
void Function(FlutterErrorDetails) reportError = FlutterError.reportError;

/// Сколько ждём ход бота, прежде чем сыграть запасной.
const Duration kBotTimeout = Duration(seconds: 8);

/// Подсказку ждут, глядя на экран: дольше этого — запасной ход.
const Duration kHintTimeout = Duration(milliseconds: 3000);

/// Результат [call] в собственном `Future<T>`. Чужой `Future` может быть
/// подтипом (у бота, который всегда бросает, — `Future<Never>`), и тогда
/// `.timeout` с запасным значением падает на проверке типа, а ошибка
/// исходного `Future` остаётся неперехваченной. Синхронный бросок тоже
/// становится ошибкой `Future`.
Future<T> ownFuture<T>(Future<T> Function() call) {
  final c = Completer<T>();
  try {
    call().then(c.complete, onError: c.completeError);
  } catch (e, s) {
    c.completeError(e, s);
  }
  return c.future;
}

Future<void> realWait(Duration d) => d <= Duration.zero ? Future<void>.value() : Future<void>.delayed(d);

/// Длительности анимаций с учётом скорости.
final class MatchTimings {
  const MatchTimings({this.speed = 1, this.reduceMotion = false});

  /// 1, 1.5 или 2.
  final double speed;
  final bool reduceMotion;

  Duration _ms(num v) => Duration(milliseconds: (v / speed * (reduceMotion ? 0.5 : 1)).round());

  /// 220–380 мс: чем дальше, тем дольше.
  Duration flight(double squares) => _ms(220 + 160 * min(squares, 7) / 7);
  Duration get undo => _ms(200);

  /// «Думающая» пауза 400–900 мс: чем больше ходов на выбор, тем дольше.
  Duration think(int moves) => _ms(400 + min(500, moves * 12));
}

/// Итог партии для статистики, достижений и рекламы.
@immutable
final class MatchSummary {
  const MatchSummary({
    required this.result,
    required this.human,
    required this.level,
    required this.plies,
    required this.resigned,
    required this.usedHints,
    required this.duration,
    this.maxDeficit = 0,
    this.finalBalance = 0,
    this.mateBy,
    this.promotions = 0,
    this.finishedAt,
    this.startedAt,
    this.aiThinkMs = const [],
    this.aiTimeouts = 0,
  });

  final GameResult result;
  final Side human;
  final BotLevel level;

  /// Сыграно полуходов.
  final int plies;
  final bool resigned;
  final int usedHints;
  final Duration duration;

  /// Наибольшее устойчивое отставание человека по материалу за партию
  /// (пешки): мгновенное отставание посреди размена не считается.
  final int maxDeficit;

  /// Перевес человека по материалу в конце партии (пешки; минус — отставание).
  final int finalBalance;

  /// Чем человек поставил мат: фигура, стоящая после матующего хода (при
  /// превращении — новая фигура).
  final Role? mateBy;

  /// Сколько раз пешка человека стала ферзём.
  final int promotions;
  final DateTime? finishedAt;

  /// Когда партия началась: турнир недели засчитывает её только той неделе,
  /// в которую она начата.
  final DateTime? startedAt;

  /// Сколько думал компьютер над каждым ходом с выбором (мс).
  final List<int> aiThinkMs;

  /// Сколько раз бот не уложился в [kBotTimeout] и ходил запасной.
  final int aiTimeouts;

  /// Ходов партии в шахматном счёте (пара полуходов — один ход).
  int get turns => (plies + 1) ~/ 2;
  bool get humanWon => result.winner == human;
  bool get isDraw => result.isDraw;

  /// Партия закончилась матом — чьим, смотрите [humanWon].
  bool get checkmate => result.end == GameEnd.checkmate;
}

abstract interface class MatchStore {
  Future<void> save(Map<String, Object?> json);
  Future<void> clear();
}

/// Партия человека против ИИ или вдвоём: очередь, ввод, анимации, ход ИИ,
/// сохранение.
///
/// Весь ввод идёт через методы контроллера, а наружу — только неизменяемый
/// [MatchState]. Время ожидания и выбор хода ИИ подставляются, поэтому
/// контроллер целиком проверяется тестами без экрана.
class MatchController extends ValueNotifier<MatchState> {
  MatchController._(
    this._game,
    MatchState initial, {
    required this.level,
    required BotChooser bot,
    required HintChooser hinter,
    required Waiter wait,
    required this.timings,
    this.store,
    this.onFinished,
    this.autoConfirm = true,
    this.onHumanPlay,
    this.duo = false,
  }) : _bot = bot,
       _hinter = hinter,
       _wait = wait,
       super(initial);

  /// Новая партия против ИИ. [human] — цвет игрока; `null` — случайный.
  factory MatchController.newGame({
    required BotLevel level,
    Side? human,
    BotChooser bot = quickBot,
    HintChooser hinter = quickHint,
    Waiter wait = realWait,
    MatchTimings timings = const MatchTimings(),
    MatchStore? store,
    void Function(MatchSummary)? onFinished,
    bool autoConfirm = true,
    Random? random,
  }) {
    final side = human ?? ((random ?? Random()).nextBool() ? Side.white : Side.black);
    final game = ChessGame.initial();
    return MatchController._(
      game,
      MatchState(phase: MatchPhase.aiThinking, game: game, human: side, level: level),
      level: level,
      bot: bot,
      hinter: hinter,
      wait: wait,
      timings: timings,
      store: store,
      onFinished: onFinished,
      autoConfirm: autoConfirm,
    );
  }

  /// Вдвоём на одном устройстве: доска поворачивается к тому, чей ход.
  factory MatchController.duo({
    Waiter wait = realWait,
    MatchTimings timings = const MatchTimings(),
    MatchStore? store,
    void Function(MatchSummary)? onFinished,
    bool autoConfirm = true,
  }) {
    final game = ChessGame.initial();
    return MatchController._(
      game,
      MatchState(phase: MatchPhase.humanMove, game: game, human: Side.white, level: BotLevel.amateur, duo: true),
      level: BotLevel.amateur,
      bot: quickBot,
      hinter: quickHint,
      wait: wait,
      timings: timings,
      store: store,
      onFinished: onFinished,
      autoConfirm: autoConfirm,
      duo: true,
    );
  }

  /// Партия с позиции (обучение, задачи). Человек ходит первым. С
  /// [onHumanPlay] — одиночный ход: контроллер останавливается и отдаёт ход
  /// экрану.
  factory MatchController.fromPosition({
    required String fen,
    required BotLevel level,
    BotChooser bot = quickBot,
    HintChooser hinter = quickHint,
    Waiter wait = realWait,
    MatchTimings timings = const MatchTimings(),
    void Function(MatchSummary)? onFinished,
    void Function(NormalMove move)? onHumanPlay,
    Side? human,
  }) {
    final game = ChessGame.fromFen(fen);
    return MatchController._(
      game,
      MatchState(phase: MatchPhase.humanMove, game: game, human: human ?? game.turn, level: level),
      level: level,
      bot: bot,
      hinter: hinter,
      wait: wait,
      timings: timings,
      onFinished: onFinished,
      onHumanPlay: onHumanPlay,
    );
  }

  /// Продолжение сохранённой партии. `null` — сохранение не читается.
  static MatchController? resume(
    Map<String, Object?> json, {
    BotChooser bot = quickBot,
    HintChooser hinter = quickHint,
    Waiter wait = realWait,
    MatchTimings timings = const MatchTimings(),
    MatchStore? store,
    void Function(MatchSummary)? onFinished,
    bool autoConfirm = true,
  }) {
    try {
      final v = json['v'];
      if (v is! int || v > kMatchSaveVersion) return null;
      // Сданная партия: итог уже записан.
      // Партия окончена, итог записан — сохранение просто не успели стереть.
      if (json['resigned'] == true || json['finished'] == true) return null;
      final level = BotLevel.values.byName(json['level']! as String);
      final duo = json['duo'] == true;
      final game = ChessGame.fromJson((json['game']! as Map).cast<String, Object?>());
      if (game.isOver) return null;
      final human = duo ? game.turn : Side.values.byName(json['human']! as String);
      final last = game.lastMove;
      final c = MatchController._(
        game,
        MatchState(
          phase: MatchPhase.aiThinking,
          game: game,
          human: human,
          level: level,
          duo: duo,
          lastMove: last == null ? null : (last.from, last.to),
        ),
        level: level,
        bot: bot,
        hinter: hinter,
        wait: wait,
        timings: timings,
        store: store,
        onFinished: onFinished,
        autoConfirm: autoConfirm,
        duo: duo,
      );
      c._hintsUsed = (json['hints'] as int?) ?? 0;
      c._maxDeficit = (json['deficit'] as int?) ?? 0;
      c._promotions = (json['promos'] as int?) ?? 0;
      c._played = Duration(milliseconds: (json['played'] as int?) ?? 0);
      c.takeBacks = (json['takeBacks'] as int?) ?? 0;
      c._aiTimeouts = (json['aiTimeouts'] as int?) ?? 0;
      final started = json['started'];
      if (started is int) c._startedAt = DateTime.fromMillisecondsSinceEpoch(started);
      return c;
    } catch (_) {
      return null;
    }
  }

  /// Партия без несыгранного хода человека.
  ChessGame _game;

  /// Ход человека сделан на доске, но ещё не передан.
  ChessGame? _pending;

  final BotLevel level;
  final BotChooser _bot;
  final HintChooser _hinter;
  final Waiter _wait;
  MatchTimings timings;
  final MatchStore? store;
  final void Function(MatchSummary)? onFinished;
  final void Function(NormalMove move)? onHumanPlay;

  /// Ход передаётся сам, как только фигура встала. Выключено — кнопка
  /// «Готово», и ход можно переиграть до неё.
  bool autoConfirm;

  /// Можно ли брать ходы назад. В турнире — нельзя: экран выключает.
  bool allowTakeBack = true;

  /// Сколько раз брали ход назад (уже переданный) — для лимита, сводки и
  /// метрики. Сохраняется вместе с партией: выход и возврат лимит не сбросит.
  int takeBacks = 0;

  /// «Отменить» сейчас заберёт уже переданный ход (а не вернёт несыгранный):
  /// такой откат считается в лимит.
  bool get undoIsTakeBack => _pending == null && _takeBackPlies > 0;

  /// Сколько полуходов отменит «Отменить», когда ход уже передан: против
  /// компьютера — его ответ и свой ход, вдвоём — ход соперника. 0 — нечего.
  int get _takeBackPlies {
    if (!allowTakeBack || onHumanPlay != null || _pending != null) return 0;
    if (value.phase != MatchPhase.humanMove || _game.isOver) return 0;
    final n = duo ? 1 : 2;
    return _game.ply >= n ? n : 0;
  }

  /// Вдвоём на одном устройстве: ИИ нет, ходят по очереди два человека.
  final bool duo;

  int _gen = 0;

  /// Сквозные на всё приложение: новый контроллер не должен повторить id
  /// прошлого — иначе доска не запустит анимацию.
  static int _flightSeq = 0;
  int get _nextFlightId => ++_flightSeq;

  bool _disposed = false;
  int _hintsUsed = 0;
  int _maxDeficit = 0;
  final Stopwatch _clock = Stopwatch()..start();

  /// Время, сыгранное до «Продолжить», — длительность партии не обнуляется.
  Duration _played = Duration.zero;
  DateTime _startedAt = DateTime.now();
  final List<int> _aiThinkMs = [];
  int _aiTimeouts = 0;

  ChessGame get game => _game;
  Side get human => value.human;
  Side get ai => value.human.opposite;

  void _set(MatchState s) {
    if (_disposed) return;
    value = s;
    _lastProgress.reset();
  }

  /// Время с последнего изменения состояния — чтобы заметить зависший ход.
  final Stopwatch _lastProgress = Stopwatch()..start();

  /// Бот сейчас считает ход: с какого момента.
  Stopwatch? _botStarted;

  /// Приложение вернулось на экран. Если ход компьютера стоит без движения
  /// дольше обычного, начинаем его заново: позиция партии меняется только в
  /// конце хода, так что повтор безопасен.
  void resumeIfStuck({Duration after = const Duration(seconds: 4)}) {
    if (_disposed || value.isOver || _lastProgress.elapsed < after) return;
    const waiting = {MatchPhase.humanMove, MatchPhase.paused};
    if (waiting.contains(value.phase)) return;
    if (_botStarted != null && _botStarted!.elapsed < kBotTimeout + const Duration(seconds: 2)) return;
    final gen = ++_gen;
    unawaited(_guard(_nextTurn(gen)));
  }

  /// Приложение вернулось из фона: анимации хода компьютера даём доиграть.
  void appResumed() {
    if (value.phase == MatchPhase.aiMoving) _lastProgress.reset();
    resumeIfStuck();
  }

  Future<void> _guard(Future<void> f) => f.catchError((Object e, StackTrace s) {
    reportError(FlutterErrorDetails(exception: e, stack: s, library: 'chess/match'));
  });

  @override
  void dispose() {
    _disposed = true;
    _gen++;
    super.dispose();
  }

  // ------------------------------------------------------------ жизненный цикл

  /// Запускает партию: первый ход того, чья очередь.
  Future<void> start() => _nextTurn(++_gen);

  Future<void> _nextTurn(int gen) async {
    if (gen != _gen || _disposed) return;
    if (_game.isOver) {
      _finish();
      return;
    }
    if (duo && _game.turn != human) {
      // Доска поворачивается к следующему игроку.
      _set(value.copyWith(human: _game.turn));
    }
    if (_game.turn == human) {
      _pending = null;
      _set(
        value.copyWith(
          phase: MatchPhase.humanMove,
          game: _game,
          clearSelected: true,
          clearPromotion: true,
          clearHint: true,
          canUndo: false,
          canConfirm: false,
          notice: _game.isCheck ? MatchNotice.check : null,
          clearNotice: !_game.isCheck,
        ),
      );
      _refreshHuman();
    } else {
      await _aiTurn(gen);
    }
  }

  // --------------------------------------------------------------- человек

  void _refreshHuman({Square? select}) {
    if (value.phase != MatchPhase.humanMove) return;
    if (_pending != null) {
      _set(
        value.copyWith(
          game: _pending,
          movable: const {},
          targets: const {},
          clearSelected: true,
          canUndo: true,
          canConfirm: true,
        ),
      );
      return;
    }
    final moves = _game.allMoves();
    final movable = {for (final m in moves) m.from};
    var sel = select ?? value.selected;
    if (sel != null && !movable.contains(sel)) sel = null;
    // Выбрали фигуру с ходами — «этой не сходить» больше не к месту.
    final stale =
        select != null && (value.notice == MatchNotice.cannotMove || value.notice == MatchNotice.mustAnswerCheck);
    if (stale) {
      _set(value.copyWith(notice: _game.isCheck ? MatchNotice.check : null, clearNotice: !_game.isCheck));
    }
    _set(
      value.copyWith(
        game: _game,
        movable: movable,
        selected: sel,
        clearSelected: sel == null,
        targets: sel == null ? const {} : _game.targetsFrom(sel),
        canUndo: _takeBackPlies > 0,
        canConfirm: false,
      ),
    );
  }

  bool get _accepting =>
      value.phase == MatchPhase.humanMove && _pending == null && value.promotion == null && !value.hintBusy;

  /// Нажатие на клетку.
  void tapSquare(Square sq) {
    if (!_accepting) return;
    final sel = value.selected;
    if (sel != null && value.targets.contains(sq)) {
      _tryMove(sel, sq);
      return;
    }
    if (sel == sq) {
      _set(value.copyWith(clearSelected: true, targets: const {}));
      return;
    }
    if (value.movable.contains(sq)) {
      _refreshHuman(select: sq);
      return;
    }
    final piece = _game.pieceAt(sq);
    if (piece != null && piece.color == human) {
      _set(value.copyWith(notice: _game.isCheck ? MatchNotice.mustAnswerCheck : MatchNotice.cannotMove));
    }
    _set(value.copyWith(clearSelected: true, targets: const {}));
  }

  /// Перетаскивание: `true`, если ход состоялся (или ждёт выбора фигуры).
  bool drop(Square from, Square to) {
    if (!_accepting || !value.movable.contains(from)) return false;
    if (!_game.targetsFrom(from).contains(to)) return false;
    _tryMove(from, to, animate: false);
    return true;
  }

  /// Куда может пойти фигура — пока её тащат.
  Set<Square> previewFrom(Square from) {
    if (!_accepting || !value.movable.contains(from)) return const {};
    return _game.targetsFrom(from);
  }

  void _tryMove(Square from, Square to, {bool animate = true}) {
    if (_game.isPromotion(from, to)) {
      _set(value.copyWith(promotion: (from, to), selected: from, targets: const {}));
      _promoteAnimate = animate;
      return;
    }
    _apply(
      NormalMove(from: from, to: to),
      animate: animate,
    );
  }

  bool _promoteAnimate = true;

  /// Выбор фигуры для превращения; `null` — передумал, пешка остаётся.
  void choosePromotion(Role? role) {
    final p = value.promotion;
    if (p == null || value.phase != MatchPhase.humanMove) return;
    if (role == null) {
      _set(value.copyWith(clearPromotion: true, clearSelected: true, targets: const {}));
      _refreshHuman();
      return;
    }
    _set(value.copyWith(clearPromotion: true));
    _apply(
      NormalMove(from: p.$1, to: p.$2, promotion: role),
      animate: _promoteAnimate,
    );
  }

  void _apply(NormalMove move, {bool animate = true}) {
    final before = _game;
    final ChessGame after;
    try {
      after = before.play(move);
    } catch (e, s) {
      reportError(FlutterErrorDetails(exception: e, stack: s, library: 'chess/move'));
      _refreshHuman();
      return;
    }
    _pending = after;
    final flight = _flightFor(before, after.lastMove!, animate: animate);
    // Подсказка сыграна или ход сделан мимо неё — стрелка больше не нужна.
    _set(
      value.copyWith(
        flight: flight,
        lastMove: (after.lastMove!.from, after.lastMove!.to),
        clearHint: true,
        clearNotice: true,
      ),
    );
    _refreshHuman();
    if (autoConfirm) {
      // Сначала фигура долетает: вдвоём доска иначе повернулась бы посреди
      // полёта. Отменил ход за это время — confirm ничего не сделает.
      final pending = _pending;
      unawaited(
        _guard(
          _wait(flight.duration + _hold(flight)).then((_) {
            if (identical(_pending, pending)) return confirm();
          }),
        ),
      );
    }
  }

  Flight _flightFor(ChessGame before, NormalMove m, {bool animate = true, bool reverse = false}) {
    final piece = before.pieceAt(m.from)!;
    Piece? captured = before.pieceAt(m.to);
    Square? capturedAt = captured == null ? null : m.to;
    if (captured == null && piece.role == Role.pawn && m.from.file != m.to.file) {
      // Взятие на проходе: пешка соперника стоит рядом, а не на клетке хода.
      capturedAt = Square.fromCoords(m.to.file, m.from.rank);
      captured = before.pieceAt(capturedAt);
    }
    Square? rookFrom;
    Square? rookTo;
    if (piece.role == Role.king && (m.to.file - m.from.file).abs() == 2) {
      final rank = m.from.rank;
      final kingSide = m.to.file > m.from.file;
      rookFrom = Square.fromCoords(kingSide ? File.h : File.a, rank);
      rookTo = Square.fromCoords(kingSide ? File.f : File.d, rank);
    }
    final dx = (m.to.file - m.from.file).abs();
    final dy = (m.to.rank - m.from.rank).abs();
    final dist = sqrt(dx * dx + dy * dy);
    return Flight(
      id: _nextFlightId,
      piece: piece,
      from: m.from,
      to: m.to,
      duration: !animate ? Duration.zero : (reverse ? timings.undo : timings.flight(dist)),
      reverse: reverse,
      captured: captured,
      capturedAt: capturedAt,
      rookFrom: rookFrom,
      rookTo: rookTo,
    );
  }

  /// Вернуть несыгранный ход: фигура летит обратно.
  void undo() {
    final p = _pending;
    if (p == null) {
      unawaited(_takeBack());
      return;
    }
    if (value.phase != MatchPhase.humanMove) return;
    _pending = null;
    final m = p.lastMove!;
    final last = _game.lastMove;
    _set(
      value.copyWith(
        flight: _flightFor(_game, m, reverse: true),
        lastMove: last == null ? null : (last.from, last.to),
        clearLastMove: last == null,
        clearNotice: true,
      ),
    );
    _refreshHuman();
  }

  /// Взять ход назад: ход уже передан (или ответ компьютера уже сделан).
  /// Против компьютера отменяются его ответ и свой ход, вдвоём — последний
  /// ход соперника.
  Future<void> _takeBack() async {
    final n = _takeBackPlies;
    if (n == 0) return;
    final before = _game;
    final last = before.lastMove!;
    _game = before.undo(n);
    takeBacks++;
    if (duo) _set(value.copyWith(human: _game.turn));
    final prev = _game.lastMove;
    _set(
      value.copyWith(
        game: _game,
        // Назад летит последний ход; если отменяли два, первый просто исчезает.
        flight: n == 1 ? _flightFor(_game, last, reverse: true) : null,
        lastMove: prev == null ? null : (prev.from, prev.to),
        clearLastMove: prev == null,
        clearSelected: true,
        clearHint: true,
        targets: const {},
        notice: _game.isCheck ? MatchNotice.check : null,
        clearNotice: !_game.isCheck,
      ),
    );
    _refreshHuman();
    await _save();
  }

  /// Передать ход.
  Future<void> confirm() async {
    final p = _pending;
    if (value.phase != MatchPhase.humanMove || p == null) return;
    // Пока грузится ролик за подсказку или она считается — ход не передаём.
    if (value.hintBusy) return;
    final gen = _gen;
    final move = p.lastMove!;
    _pending = null;
    _game = p;
    if (!duo && move.promotion == Role.queen) _promotions++;
    final single = onHumanPlay;
    if (single != null) {
      _set(
        value.copyWith(
          phase: MatchPhase.paused,
          game: _game,
          clearSelected: true,
          movable: const {},
          targets: const {},
          canUndo: false,
          canConfirm: false,
        ),
      );
      single(move);
      return;
    }
    _set(
      value.copyWith(
        phase: _game.isOver ? MatchPhase.humanMove : MatchPhase.aiThinking,
        game: _game,
        clearSelected: true,
        movable: const {},
        targets: const {},
        canUndo: false,
        canConfirm: false,
        clearHint: true,
        notice: _game.isCheck && !_game.isOver ? MatchNotice.opponentCheck : null,
      ),
    );
    await _save();
    if (gen != _gen) return;
    await _nextTurn(gen);
  }

  int _promotions = 0;

  // ------------------------------------------------------------------- ИИ

  Future<void> _aiTurn(int gen) async {
    _set(
      value.copyWith(
        phase: MatchPhase.aiThinking,
        game: _game,
        clearSelected: true,
        movable: const {},
        targets: const {},
        clearHint: true,
      ),
    );
    final legal = _game.allMoves();
    final watch = Stopwatch()..start();
    _botStarted = watch;
    final before = _game;
    NormalMove chosen;
    try {
      chosen = legal.length == 1
          ? legal.single
          // Движок может не ответить (так бывает после блокировки экрана) —
          // партия не должна висеть: через [kBotTimeout] ходим запасным.
          : await ownFuture(() => _bot(before, level)).timeout(
              kBotTimeout,
              onTimeout: () {
                _aiTimeouts++;
                return quickMove(before);
              },
            );
      if (legal.length > 1) _aiThinkMs.add(watch.elapsedMilliseconds);
    } catch (error, stack) {
      reportError(FlutterErrorDetails(exception: error, stack: stack, library: 'chess/bot'));
      chosen = quickMove(before);
    }
    if (identical(_botStarted, watch)) _botStarted = null;
    if (gen != _gen || _disposed) return;
    // Ход обязан быть допустимым: иначе партия встанет на повторе.
    if (!before.isLegal(chosen)) chosen = quickMove(before);
    final left = _t(timings.think(legal.length)) - watch.elapsed;
    if (left > Duration.zero) await _wait(left);
    if (gen != _gen || _disposed) return;

    final after = before.play(chosen);
    final flight = _flightFor(before, after.lastMove!);
    final dur = _t(flight.duration);
    _set(
      value.copyWith(
        phase: MatchPhase.aiMoving,
        game: after,
        flight: Flight(
          id: flight.id,
          piece: flight.piece,
          from: flight.from,
          to: flight.to,
          duration: dur,
          captured: flight.captured,
          capturedAt: flight.capturedAt,
          rookFrom: flight.rookFrom,
          rookTo: flight.rookTo,
        ),
        lastMove: (after.lastMove!.from, after.lastMove!.to),
      ),
    );
    // Своя схватка соперника тоже доигрывается, прежде чем ход перейдёт.
    await _wait(dur + _hold(value.flight!));
    if (gen != _gen || _disposed) return;
    _game = after;
    await _save();
    await _nextTurn(gen);
  }

  Duration _t(Duration d) => value.fast ? d ~/ 2 : d;

  /// Сколько держать ход после посадки фигуры — бой при взятии. Задаёт
  /// экран (он знает армию и настройки). Без этого ответ соперника начинался
  /// посреди схватки и обрывал её.
  Duration Function(Flight f)? battleHold;

  Duration _hold(Flight f) => battleHold?.call(f) ?? Duration.zero;

  /// «Быстрее ×2» на ходу ИИ.
  void toggleFast() => _set(value.copyWith(fast: !value.fast));

  // --------------------------------------------------------------- прочее

  bool _hintPending = false;

  /// Кнопка «Отменить» в ожидании, пока грузится ролик за отмену.
  void setUndoWaiting(bool waiting) {
    if (_disposed) return;
    _set(value.copyWith(undoBusy: waiting));
  }

  /// Кнопка подсказки в ожидании, пока грузится ролик за неё.
  void setHintWaiting(bool waiting) {
    if (_disposed || _hintPending) return;
    _set(value.copyWith(hintBusy: waiting));
    // Пока ждали ролик, автопередача хода пропустила свой момент — передаём.
    if (!waiting && autoConfirm && _pending != null) unawaited(_guard(confirm()));
  }

  /// Подсказка: лучший ход стрелкой. Несыгранный ход возвращается — подсказка
  /// считается от начала хода.
  Future<bool> showHint() async {
    if (duo || value.phase != MatchPhase.humanMove || _hintPending) return false;
    if (value.promotion != null) choosePromotion(null);
    if (_pending != null) undo();
    _hintPending = true;
    _set(value.copyWith(hintBusy: true, clearSelected: true, targets: const {}));
    final gen = _gen;
    final game = _game;
    NormalMove? move;
    try {
      move = await ownFuture(() => _hinter(game)).timeout(kHintTimeout, onTimeout: () => quickMove(game));
    } catch (e, s) {
      reportError(FlutterErrorDetails(exception: e, stack: s, library: 'chess/hint'));
      try {
        move = game.isOver ? null : quickMove(game);
      } catch (_) {
        move = null;
      }
    }
    _hintPending = false;
    if (_disposed) return false;
    _set(value.copyWith(hintBusy: false));
    // Пока считали, ход мог смениться: старая стрелка в новый ход не нужна.
    if (move == null || gen != _gen || !identical(_game, game) || value.phase != MatchPhase.humanMove) {
      return false;
    }
    if (!game.isLegal(move)) return false;
    _hintsUsed++;
    _set(value.copyWith(hint: (move.from, move.to)));
    // Фигура подсказки — сразу выбрана: остаётся нажать на клетку.
    _refreshHuman(select: move.from);
    return true;
  }

  /// Сдаться. По умолчанию сдаётся тот, чей ход ([human]); вдвоём — та
  /// сторона, чьё меню открыто.
  Future<void> resign({Side? loser}) async {
    if (_game.isOver || value.isOver) return;
    _gen++;
    // Фигура ИИ ещё летит, а партия в состоянии уже после его хода; или
    // человек сделал ход, но не передал его. Если этот ход закончил партию,
    // итог — его, а не сдача.
    final shown = _pending ?? value.game;
    _pending = null;
    if (shown.isOver && shown.ply > _game.ply) {
      _game = shown;
      _finish();
      return;
    }
    final l = loser ?? human;
    _finish(resignedResult: GameResult(GameEnd.resign, winner: l.opposite));
  }

  /// Дев-инструмент: закончить партию сразу с итогом [result].
  void debugFinish(GameResult result) {
    if (_game.isOver || value.isOver) return;
    _gen++;
    _pending = null;
    _finish(forcedResult: result);
  }

  /// Отставание после прошлого полухода: посреди размена (ферзя взяли,
  /// ответное взятие ещё впереди) мгновенное отставание не считается —
  /// берём меньшее из двух соседних замеров.
  int? _lastDeficit;

  int get _balance => _game.materialBalance * (human == Side.white ? 1 : -1);

  void _trackDeficit() {
    if (duo) return;
    final now = -_balance;
    final steady = _lastDeficit == null ? 0 : min(now, _lastDeficit!);
    _lastDeficit = now;
    if (steady > _maxDeficit) _maxDeficit = steady;
  }

  void _finish({GameResult? resignedResult, GameResult? forcedResult}) {
    final result = resignedResult ?? forcedResult ?? _game.result!;
    if (resignedResult != null || forcedResult != null) _game = _game.finish(result);
    final last = _game.lastMove;
    final mater = last == null ? null : _game.position.board.pieceAt(last.to);
    _set(
      value.copyWith(
        phase: MatchPhase.over,
        game: _game,
        result: result,
        clearSelected: true,
        clearPromotion: true,
        movable: const {},
        targets: const {},
        canUndo: false,
        canConfirm: false,
        clearHint: true,
      ),
    );
    // Сначала пометка «окончена» в сохранении, потом итог в прогресс, потом
    // стираем сохранение: если процесс убьют посередине, «Продолжить» не
    // откроет партию снова и итог не запишется дважды.
    final summary = MatchSummary(
      result: result,
      human: human,
      level: level,
      plies: _game.ply,
      resigned: resignedResult != null,
      usedHints: _hintsUsed,
      duration: _played + _clock.elapsed,
      maxDeficit: _maxDeficit,
      finalBalance: duo ? 0 : _balance,
      mateBy: result.end == GameEnd.checkmate && result.winner == human ? mater?.role : null,
      promotions: _promotions,
      finishedAt: DateTime.now(),
      startedAt: _startedAt,
      aiThinkMs: List.unmodifiable(_aiThinkMs),
      aiTimeouts: _aiTimeouts,
    );
    final st = store;
    final Future<void>? mark = st?.save({...toJson(), 'finished': true, if (resignedResult != null) 'resigned': true});
    try {
      onFinished?.call(summary);
    } catch (e, s) {
      reportError(FlutterErrorDetails(exception: e, stack: s, library: 'chess/finish'));
    }
    if (st != null) unawaited(_guard(mark!.then((_) => st.clear())));
  }

  Map<String, Object?> toJson() => {
    'v': kMatchSaveVersion,
    'level': level.name,
    if (duo) 'duo': true,
    'human': human.name,
    'hints': _hintsUsed,
    'deficit': _maxDeficit,
    'promos': _promotions,
    'played': (_played + _clock.elapsed).inMilliseconds,
    'takeBacks': takeBacks,
    'aiTimeouts': _aiTimeouts,
    'started': _startedAt.millisecondsSinceEpoch,
    // Итог сдачи в сохранение не пишем: его метит флаг `resigned`.
    'game': _game.toJson()..remove('result'),
  };

  /// Сохранение никогда не рвёт цепочку хода: ошибка записи — в отчёт.
  Future<void> _save() async {
    _trackDeficit();
    if (_game.isOver || value.isOver) return;
    try {
      await store?.save(toJson());
    } catch (e, s) {
      reportError(FlutterErrorDetails(exception: e, stack: s, library: 'chess/save'));
    }
  }
}
