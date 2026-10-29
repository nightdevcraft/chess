import 'package:chess_engine/chess_engine.dart';
import 'package:flutter/widgets.dart';

/// Перелёт фигуры. Позиция сцены уже учитывает ход; пока полёт идёт,
/// фигура на клетке назначения не рисуется — вместо неё летящая.
@immutable
final class Flight {
  const Flight({
    required this.id,
    required this.piece,
    required this.from,
    required this.to,
    required this.duration,
    this.reverse = false,
    this.captured,
    this.capturedAt,
    this.rookFrom,
    this.rookTo,
  });

  /// Растёт с каждым новым перелётом — по нему вид запускает анимацию.
  final int id;
  final Piece piece;
  final Square from;
  final Square to;
  final Duration duration;

  /// Отмена хода: обратно по той же дуге.
  final bool reverse;

  /// Взятая фигура и её клетка (при взятии на проходе — не клетка хода).
  /// Пока фигура летит, взятая гаснет; при отмене — проявляется.
  final Piece? captured;
  final Square? capturedAt;

  /// Рокировка: ладья перелетает вместе с королём.
  final Square? rookFrom;
  final Square? rookTo;
}

/// Всё, что нужно нарисовать доске в данный момент.
@immutable
final class BoardScene {
  const BoardScene({
    required this.position,
    required this.human,
    this.orientation,
    this.movable = const {},
    this.selected,
    this.targets = const {},
    this.flight,
    this.hint,
    this.lastMove,
    this.check,
    this.promotion,
  });

  final Position position;

  /// Чей сейчас ввод: подсветки и выбор — его.
  final Side human;

  /// К кому повёрнута доска. `null` — к [human]. Вдвоём за планшетом доска
  /// не вертится: белые снизу.
  final Side? orientation;

  Side get viewer => orientation ?? human;

  /// Клетки фигур, которыми можно ходить.
  final Set<Square> movable;
  final Square? selected;

  /// Куда может пойти выбранная фигура.
  final Set<Square> targets;
  final Flight? flight;

  /// Подсказка: стрелка хода.
  final (Square, Square)? hint;

  /// Последний ход — подсветка двух клеток.
  final (Square, Square)? lastMove;

  /// Король под шахом.
  final Square? check;

  /// Ждём выбора фигуры для превращения пешки на этой клетке.
  final Square? promotion;

  bool get hasSelection => selected != null;
}
