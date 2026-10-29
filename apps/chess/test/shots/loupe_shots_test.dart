@Tags(['golden'])
library;

import 'package:chess/features/board/board_scene.dart';
import 'package:chess/features/board/board_view.dart';
import 'package:chess_engine/chess_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../golden/harness.dart';

/// Лупа при перетаскивании: палец над клеткой посреди доски и у верхнего
/// края (лупа уходит вбок). Картинки для глаз (`out/loupe_*.png`).
void main() {
  setUpAll(loadFonts);

  // Слон c3, король e8, ладья h8 — как в уроке «Слон».
  const fen = '4k2r/8/8/8/8/2B5/8/4K3 w - - 0 1';

  for (final (name, to, assist) in [
    ('loupe_mid', 'f6', 'loupe'),
    ('loupe_top', 'g7', 'loupe'),
    ('loupe_edge', 'h8', 'loupe'),
    ('lift_mid', 'f6', 'lift'),
    ('lift_top', 'g7', 'lift'),
    // Палец за краем поля: фигура упирается в рамку одинаково сверху и снизу.
    ('edge_off_top', 'f9', 'off'),
    ('edge_off_bottom', 'f0', 'off'),
    ('edge_lift_top', 'f9', 'lift'),
    ('edge_lift_bottom', 'f0', 'lift'),
  ]) {
    testWidgets(name, (tester) async {
      await setPhone(tester);
      final t = loadThemes()['night']!;
      final scene = BoardScene(
        position: ChessGame.fromFen(fen).position,
        human: Side.white,
        movable: {Square.fromName('c3')},
      );
      await tester.pumpWidget(
        app(
          Scaffold(
            body: Center(
              child: SizedBox.square(
                dimension: 380,
                child: BoardView(scene: scene, theme: t, dragAssist: assist, onDrop: (_, _) => true),
              ),
            ),
          ),
        ),
      );
      final box = tester.getRect(find.byType(BoardView));
      // Поле 8×8 внутри рамки шириной 0,42 клетки.
      final sq = box.width / (8 + 2 * 0.42);
      Offset at(String s) {
        final f = s.codeUnitAt(0) - 97;
        final r = int.parse(s[1]) - 1; // f9 / f0 — за полем сверху / снизу
        return box.topLeft + Offset(sq * 0.42 + (f + 0.5) * sq, sq * 0.42 + (7 - r + 0.5) * sq);
      }

      Offset target(String s) => switch (s[1]) {
        '9' => at('${s[0]}8').translate(0, -sq * 2),
        '0' => at('${s[0]}1').translate(0, sq * 2),
        _ => at(s),
      };
      final g = await tester.startGesture(at('c3'));
      await tester.pump(const Duration(milliseconds: 50));
      await g.moveTo(at('d4'));
      await tester.pump(const Duration(milliseconds: 50));
      await g.moveTo(target(to));
      await tester.pump(const Duration(milliseconds: 50));
      await expectLater(find.byType(BoardView), matchesGoldenFile('out/$name.png'));
      await g.up();
      await tester.pump(const Duration(seconds: 2));
    });
  }
}
