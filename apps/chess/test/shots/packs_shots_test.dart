@Tags(['golden'])
library;

import 'package:chess/core/storage/kv_store.dart';
import 'package:chess/features/board/piece_art.dart';
import 'package:chess/features/game/game_screen.dart';
import 'package:chess/features/game/match_controller.dart';
import 'package:chess/features/menu/menu_screen.dart';
import 'package:chess/features/progress/styles_screen.dart';
import 'package:chess_engine/chess_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../golden/harness.dart';

/// Наборы: экран партии и меню с фоном набора, вкладка «Наборы».
void main() {
  setUpAll(loadFonts);

  Future<void> precache(WidgetTester tester) async {
    await tester.runAsync(() async {
      for (final e in find.byType(Image).evaluate()) {
        await precacheImage((e.widget as Image).image, e);
      }
    });
    await tester.pump(const Duration(milliseconds: 300));
  }

  for (final (theme, army) in [('forum', 'romans'), ('forest', 'elves')]) {
    testWidgets('pack_game_$theme', (tester) async {
      await setPhone(tester);
      final (art, tex) = (await tester.runAsync(() async => (await loadArmy(army), await loadTexture(theme))))!;
      final c = MatchController.fromPosition(
        fen: 'r1bqk2r/pppp1ppp/2n2n2/2b1p3/2B1P3/2N2N2/PPPP1PPP/R1BQK2R w KQkq - 6 5',
        level: BotLevel.amateur,
      );
      await tester.runAsync(c.start);
      await tester.pumpWidget(
        app(GameScreen(start: const NewMatch(BotLevel.amateur), debugController: c), theme: theme, army: art, texture: tex),
      );
      await tester.pump(const Duration(seconds: 1));
      await precache(tester);
      await expectLater(find.byType(GameScreen), matchesGoldenFile('out/pack_game_$theme.png'));
    });

    testWidgets('pack_menu_$theme', (tester) async {
      await setPhone(tester);
      await tester.pumpWidget(app(const MenuScreen(), theme: theme));
      await tester.pump(const Duration(milliseconds: 300));
      await precache(tester);
      await expectLater(find.byType(MenuScreen), matchesGoldenFile('out/pack_menu_$theme.png'));
    });
  }

  testWidgets('pack_tab', (tester) async {
    await setPhone(tester);
    await tester.pumpWidget(app(const StylesScreen(), kv: MemoryKvStore()));
    await tester.pump(const Duration(milliseconds: 300));
    await precache(tester);
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('out/pack_tab.png'));
  });
}
