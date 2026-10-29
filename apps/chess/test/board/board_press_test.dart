import 'package:chess/features/board/board_scene.dart';
import 'package:chess/features/board/board_view.dart';
import 'package:chess_engine/chess_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../golden/harness.dart';

/// Фигура поднимается уже при нажатии, но простое нажатие остаётся выбором
/// фигуры (ровно один вызов), а перетаскивание — ходом.
void main() {
  const fen = '4k2r/8/8/8/8/2B5/8/4K3 w - - 0 1';

  Future<(List<Square>, List<(Square, Square)>, Offset Function(String))> pump(WidgetTester tester) async {
    final taps = <Square>[];
    final drops = <(Square, Square)>[];
    await tester.pumpWidget(app(
      Scaffold(
        body: Center(
          child: SizedBox.square(
            dimension: 380,
            child: BoardView(
              scene: BoardScene(
                position: ChessGame.fromFen(fen).position,
                human: Side.white,
                movable: {Square.fromName('c3')},
              ),
              theme: loadThemes()['night']!,
              dragAssist: 'lift',
              onTapSquare: taps.add,
              onDrop: (a, b) {
                drops.add((a, b));
                return true;
              },
            ),
          ),
        ),
      ),
    ));
    final box = tester.getRect(find.byType(BoardView));
    final sq = box.width / (8 + 2 * 0.42);
    Offset at(String s) => box.topLeft +
        Offset(sq * 0.42 + (s.codeUnitAt(0) - 97 + 0.5) * sq, sq * 0.42 + (7 - (int.parse(s[1]) - 1) + 0.5) * sq);
    return (taps, drops, at);
  }

  testWidgets('нажатие — один выбор фигуры, без хода', (tester) async {
    final (taps, drops, at) = await pump(tester);
    await tester.tapAt(at('c3'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(taps, [Square.fromName('c3')]);
    expect(drops, isEmpty);
  });

  testWidgets('удержание поднимает фигуру, отпустил — выбор без хода', (tester) async {
    final (taps, drops, at) = await pump(tester);
    final g = await tester.startGesture(at('c3'));
    await tester.pump(const Duration(milliseconds: 300));
    await g.up();
    await tester.pump(const Duration(milliseconds: 400));
    expect(drops, isEmpty);
    expect(taps.length, lessThanOrEqualTo(1));
  });

  testWidgets('перетаскивание — ход', (tester) async {
    final (taps, drops, at) = await pump(tester);
    final g = await tester.startGesture(at('c3'));
    await tester.pump(const Duration(milliseconds: 50));
    await g.moveTo(at('d4'));
    await tester.pump(const Duration(milliseconds: 50));
    await g.moveTo(at('f6'));
    await tester.pump(const Duration(milliseconds: 50));
    await g.up();
    await tester.pump(const Duration(seconds: 2));
    expect(drops, [(Square.fromName('c3'), Square.fromName('f6'))]);
    expect(taps, isEmpty);
  });
}
