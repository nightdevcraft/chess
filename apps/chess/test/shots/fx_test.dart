@Tags(['golden'])
library;

import 'package:chess/features/board/board_scene.dart';
import 'package:chess/features/board/board_theme.dart';
import 'package:chess/features/board/board_view.dart';
import 'package:chess/features/board/fx_sprites.dart';
import 'package:chess/features/board/piece_art.dart';
import 'package:chess_engine/chess_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../golden/harness.dart';

/// Кадры эффектов на доске: праздник победы и след хода. Не проверка —
/// картинки для глаз (`out/fx_*.png`).
void main() {
  setUpAll(loadFonts);

  // Мат в 4 хода: чёрный король на e8 под матом, белый — на e1.
  const mate = 'r1bqkb1r/pppp1Qpp/2n2n2/4p3/2B1P3/8/PPPP1PPP/RNB1K1NR b KQkq - 0 4';

  Future<BoardTheme> theme(WidgetTester tester, {String win = 'fall', String trail = 'none'}) async {
    final (art, tex, fx) = (await tester.runAsync(
      () async => (await loadArmy('romans'), await loadTexture('walnut'), await loadFxSprites()),
    ))!;
    expect(fx, isNotNull);
    return loadThemes()['walnut']!.withTexture(tex).withCosmetics(pieceArt: art, fx: fx, winFx: win, trail: trail, battleArt: art);
  }

  Widget board(BoardTheme t, BoardScene scene, {bool celebrate = false, bool battle = false}) => app(
        Scaffold(
          body: Center(
            child: SizedBox.square(
              dimension: 380,
              child: BoardView(scene: scene, theme: t, celebrate: celebrate, winner: Side.white, battle: battle),
            ),
          ),
        ),
        theme: 'walnut',
      );

  for (final kind in ['fall', 'crown', 'fireworks', 'starfall', 'triumph', 'bloom']) {
    testWidgets('fx_win_$kind', (tester) async {
      await setPhone(tester);
      final t = await theme(tester, win: kind);
      final scene = BoardScene(position: ChessGame.fromFen(mate).position, human: Side.white);
      await tester.pumpWidget(board(t, scene));
      await tester.pumpWidget(board(t, scene, celebrate: true));
      var at = 0;
      for (final (i, ms) in [(1, 900), (2, 1500), (3, 2700)]) {
        await tester.pump(Duration(milliseconds: ms - at));
        at = ms;
        await expectLater(find.byType(BoardView), matchesGoldenFile('out/fx_win_${kind}_$i.png'));
      }
    });
  }

  for (final kind in ['stardust', 'magic', 'shadow', 'ink', 'flame', 'ripple', 'wind', 'lightning']) {
    testWidgets('fx_trail_$kind', (tester) async {
      await setPhone(tester);
      final t = await theme(tester, trail: kind);
      final before = ChessGame.fromFen(kInitialFEN);
      final after = before.playUci('g1f3');
      final still = BoardScene(position: before.position, human: Side.white);
      final moving = BoardScene(
        position: after.position,
        human: Side.white,
        flight: Flight(
          id: 1,
          piece: const Piece(color: Side.white, role: Role.knight),
          from: Square.fromName('g1'),
          to: Square.fromName('f3'),
          duration: const Duration(milliseconds: 1000),
        ),
      );
      await tester.pumpWidget(board(t, still));
      await tester.pumpWidget(board(t, moving));
      var at = 0;
      for (final (i, ms) in [(1, 300), (2, 600), (3, 920)]) {
        await tester.pump(Duration(milliseconds: ms - at));
        at = ms;
        await expectLater(find.byType(BoardView), matchesGoldenFile('out/fx_trail_${kind}_$i.png'));
      }
    });
  }

  testWidgets('fx_battle', (tester) async {
    await setPhone(tester);
    final t = await theme(tester);
    final before = ChessGame.fromFen('rnbqkbnr/pppp1ppp/8/4p3/8/5N2/PPPPPPPP/RNBQKB1R w KQkq - 0 2');
    final after = before.playUci('f3e5');
    final still = BoardScene(position: before.position, human: Side.white);
    final moving = BoardScene(
      position: after.position,
      human: Side.white,
      flight: Flight(
        id: 1,
        piece: const Piece(color: Side.white, role: Role.knight),
        from: Square.fromName('f3'),
        to: Square.fromName('e5'),
        duration: const Duration(milliseconds: 400),
        captured: const Piece(color: Side.black, role: Role.pawn),
        capturedAt: Square.fromName('e5'),
      ),
    );
    await tester.pumpWidget(board(t, still, battle: true));
    await tester.pumpWidget(board(t, moving, battle: true));
    var at = 0;
    for (final (i, ms) in [(1, 300), (2, 1000), (3, 1150), (4, 1500)]) {
      await tester.pump(Duration(milliseconds: ms - at));
      at = ms;
      await expectLater(find.byType(BoardView), matchesGoldenFile('out/fx_battle_$i.png'));
    }
  });
}
