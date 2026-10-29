import 'dart:math';

import 'package:chess_engine/chess_engine.dart';
import 'package:flutter/widgets.dart';

/// Геометрия доски 8×8 в рамке. Единица — сторона клетки: доска с рамкой
/// занимает [units] клеток по каждой стороне и вписывается в центр области.
final class BoardGeometry {
  BoardGeometry(this.size, {required this.viewer});

  /// Ширина рамки в клетках: в ней стоят буквы и цифры.
  static const double frameK = 0.42;
  static const double units = 8 + 2 * frameK;

  /// Для раскладок, общих с Нардами: доска квадратная.
  static const double hUnits = units;
  static const double wUnits = units;
  static double heightForWidth(double width) => width;

  final Size size;

  /// Кто сидит снизу.
  final Side viewer;

  /// Сторона клетки.
  late final double sq = min(size.width, size.height) / units;

  /// Для эффектов, общих с Нардами: размер «ряда» — клетка.
  double get rowH => sq;

  late final Rect board = Rect.fromCenter(
    center: size.center(Offset.zero),
    width: sq * units,
    height: sq * units,
  );

  /// Поле 8×8 без рамки.
  late final Rect inner = board.deflate(sq * frameK);

  bool get _flip => viewer == Side.black;

  Rect squareRect(Square s) {
    final col = _flip ? 7 - s.file : s.file;
    final row = _flip ? s.rank : 7 - s.rank;
    return Rect.fromLTWH(inner.left + col * sq, inner.top + row * sq, sq, sq);
  }

  Offset center(Square s) => squareRect(s).center;

  /// Клетка под точкой; `null` — мимо поля.
  Square? hit(Offset p) {
    if (!inner.contains(p)) return null;
    final col = ((p.dx - inner.left) / sq).floor().clamp(0, 7);
    final row = ((p.dy - inner.top) / sq).floor().clamp(0, 7);
    final file = _flip ? 7 - col : col;
    final rank = _flip ? row : 7 - row;
    return Square.fromCoords(File(file), Rank(rank));
  }

  /// Подпись вертикали [file] — в нижней полосе рамки.
  Offset fileLabel(int file) {
    final col = _flip ? 7 - file : file;
    return Offset(inner.left + (col + 0.5) * sq, inner.bottom + sq * frameK / 2);
  }

  /// Подпись горизонтали [rank] — в левой полосе рамки.
  Offset rankLabel(int rank) {
    final row = _flip ? rank : 7 - rank;
    return Offset(inner.left - sq * frameK / 2, inner.top + (row + 0.5) * sq);
  }
}
