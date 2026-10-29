import 'dart:ui';

import 'package:chess/features/board/board_geometry.dart';
import 'package:chess_engine/chess_engine.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const size = Size(400, 400);

  for (final viewer in Side.values) {
    test('${viewer.name} снизу: каждая клетка попадает сама в себя', () {
      final g = BoardGeometry(size, viewer: viewer);
      for (var i = 0; i < 64; i++) {
        final sq = Square(i);
        expect(g.hit(g.center(sq)), sq, reason: sq.name);
      }
    });
  }

  test('белые снизу: a1 в левом нижнем углу, у чёрных — в правом верхнем', () {
    final w = BoardGeometry(size, viewer: Side.white);
    final b = BoardGeometry(size, viewer: Side.black);
    final a1w = w.center(Square.fromName('a1'));
    final h8w = w.center(Square.fromName('h8'));
    expect(a1w.dx < h8w.dx && a1w.dy > h8w.dy, isTrue);
    final a1b = b.center(Square.fromName('a1'));
    final h8b = b.center(Square.fromName('h8'));
    expect(a1b.dx > h8b.dx && a1b.dy < h8b.dy, isTrue);
  });

  test('вне доски — ничего', () {
    final g = BoardGeometry(size, viewer: Side.white);
    expect(g.hit(const Offset(1, 1)), isNull);
  });
}
