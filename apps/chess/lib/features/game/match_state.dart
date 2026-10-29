import 'package:chess/features/board/board_scene.dart';
import 'package:chess_engine/chess_engine.dart';
import 'package:flutter/foundation.dart';

enum MatchPhase {
  /// Ход человека.
  humanMove,

  /// ИИ думает.
  aiThinking,

  /// Фигура ИИ летит.
  aiMoving,

  /// Ход человека сыгран в одиночном режиме (обучение, задачи) — дальше
  /// решает экран.
  paused,

  over,
}

/// Короткое сообщение внизу экрана. Текст — в интерфейсе, контроллер
/// отдаёт только код.
enum MatchNotice {
  /// «Шах!» — королю человека.
  check,

  /// «Шах сопернику».
  opponentCheck,

  /// «Этой фигурой сейчас не сходить».
  cannotMove,

  /// «Король под шахом — сначала защитите его».
  mustAnswerCheck,
}

/// Снимок партии для интерфейса. Неизменяемый: контроллер собирает новый на
/// каждое событие.
@immutable
final class MatchState {
  const MatchState({
    required this.phase,
    required this.game,
    required this.human,
    required this.level,
    this.selected,
    this.movable = const {},
    this.targets = const {},
    this.promotion,
    this.canUndo = false,
    this.canConfirm = false,
    this.flight,
    this.result,
    this.lastMove,
    this.hint,
    this.notice,
    this.noticeId = 0,
    this.fast = false,
    this.hintBusy = false,
    this.undoBusy = false,
    this.duo = false,
  });

  /// Вдвоём на одном устройстве: [human] — тот, чей сейчас ход, доска
  /// повёрнута к нему.
  final bool duo;

  final MatchPhase phase;

  /// Партия как её видит игрок: с ходом, который он сделал, но ещё не
  /// передал.
  final ChessGame game;
  final Side human;
  final BotLevel level;
  final Square? selected;
  final Set<Square> movable;
  final Set<Square> targets;

  /// Пешка дошла до последней горизонтали: ждём выбора фигуры.
  final (Square, Square)? promotion;
  final bool canUndo;
  final bool canConfirm;
  final Flight? flight;
  final GameResult? result;
  final (Square, Square)? lastMove;
  final (Square, Square)? hint;

  final MatchNotice? notice;
  final int noticeId;

  /// Ход ИИ ускорен кнопкой «Быстрее ×2».
  final bool fast;

  /// Подсказка считается — кнопка показывает ожидание.
  final bool hintBusy;

  /// Грузится ролик за отмену хода — кнопка «Отменить» показывает ожидание.
  final bool undoBusy;

  Position get position => game.position;

  /// Номер хода в шахматной записи: 1. e4 e5 — первый.
  int get moveNumber => game.position.fullmoves;

  bool get isHumanTurn => phase == MatchPhase.humanMove;
  bool get isOver => phase == MatchPhase.over;

  BoardScene get scene => BoardScene(
    position: game.position,
    human: human,
    movable: phase == MatchPhase.humanMove && promotion == null ? movable : const {},
    selected: selected,
    targets: promotion == null ? targets : const {},
    flight: flight,
    hint: hint,
    lastMove: lastMove,
    check: game.isCheck ? game.position.board.kingOf(game.turn) : null,
    promotion: promotion?.$1,
  );

  MatchState copyWith({
    MatchPhase? phase,
    ChessGame? game,
    Square? selected,
    bool clearSelected = false,
    Set<Square>? movable,
    Set<Square>? targets,
    (Square, Square)? promotion,
    bool clearPromotion = false,
    bool? canUndo,
    bool? canConfirm,
    Flight? flight,
    GameResult? result,
    (Square, Square)? lastMove,
    bool clearLastMove = false,
    (Square, Square)? hint,
    bool clearHint = false,
    MatchNotice? notice,
    bool clearNotice = false,
    bool? fast,
    bool? hintBusy,
    bool? undoBusy,
    Side? human,
  }) {
    return MatchState(
      phase: phase ?? this.phase,
      game: game ?? this.game,
      human: human ?? this.human,
      level: level,
      selected: clearSelected ? null : (selected ?? this.selected),
      movable: movable ?? this.movable,
      targets: targets ?? this.targets,
      promotion: clearPromotion ? null : (promotion ?? this.promotion),
      canUndo: canUndo ?? this.canUndo,
      canConfirm: canConfirm ?? this.canConfirm,
      flight: flight ?? this.flight,
      result: result ?? this.result,
      lastMove: clearLastMove ? null : (lastMove ?? this.lastMove),
      hint: clearHint ? null : (hint ?? this.hint),
      notice: clearNotice ? null : (notice ?? this.notice),
      noticeId: notice != null ? noticeId + 1 : noticeId,
      fast: fast ?? this.fast,
      hintBusy: hintBusy ?? this.hintBusy,
      undoBusy: undoBusy ?? this.undoBusy,
      duo: duo,
    );
  }
}
