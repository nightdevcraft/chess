@Tags(['golden'])
library;

import 'dart:convert';
import 'dart:io' show File;

import 'package:chess/core/storage/kv_store.dart';
import 'package:chess/features/board/piece_art.dart';
import 'package:chess/features/events/seasonal_events.dart';
import 'package:chess/features/game/game_screen.dart';
import 'package:chess/features/game/match_controller.dart';
import 'package:chess/features/progress/styles_screen.dart';
import 'package:chess/features/puzzles/puzzles_screen.dart';
import 'package:chess/features/tutorial/tutorial_screen.dart';
import 'package:chess_engine/chess_engine.dart' hide File;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../golden/harness.dart';

/// Кадры для карточки RuStore: телефон 390×720 при ×3 (1170×2160) — без пустоты над доской и
/// планшет 1280×720 при ×2 (2560×1440). Собирает в слайды
/// tools/store/compose.py. `out/store_*.png`.
void main() {
  setUpAll(loadFonts);
  setUp(() => eventClock = () => DateTime(2026, 10, 4));

  Future<void> screen(WidgetTester tester, {bool tablet = false}) async {
    tester.view.physicalSize = tablet ? const Size(2560, 1440) : const Size(1170, 2160);
    tester.view.devicePixelRatio = tablet ? 2 : 3;
    addTearDown(tester.view.reset);
  }

  Future<void> precache(WidgetTester tester) async {
    await tester.runAsync(() async {
      for (final e in find.byType(Image).evaluate()) {
        await precacheImage((e.widget as Image).image, e);
      }
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await tester.pump(const Duration(milliseconds: 300));
  }

  Future<MatchController> fromFen(WidgetTester tester, String fen, {HintChooser? hinter}) async {
    final c = MatchController.fromPosition(
      fen: fen,
      level: BotLevel.amateur,
      wait: (_) async {},
      hinter: hinter ?? quickHint,
    );
    await tester.runAsync(c.start);
    return c;
  }

  const italian = 'r1bq1rk1/pppp1ppp/2n2n2/2b1p3/2B1P3/3P1N2/PPP2PPP/RNBQ1RK1 w - - 5 6';

  for (final tablet in [false, true]) {
    final p = tablet ? 'store_t' : 'store_';

    testWidgets('${p}01_game', (tester) async {
      await screen(tester, tablet: tablet);
      final c = await fromFen(tester, italian, hinter: (g) async => g.parseUci('f3g5'));
      await tester.runAsync(c.showHint);
      await tester.pumpWidget(app(GameScreen(start: const NewMatch(BotLevel.amateur), debugController: c)));
      await tester.pump(const Duration(seconds: 1));
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('out/${p}01_game.png'));
    });

    for (final (n, theme, army) in [('02_rome', 'forum', 'romans'), ('03_forest', 'forest', 'elves')]) {
      testWidgets('$p$n', (tester) async {
        await screen(tester, tablet: tablet);
        final (art, tex) = (await tester.runAsync(() async => (await loadArmy(army), await loadTexture(theme))))!;
        final c = await fromFen(tester, 'r1bqk2r/pppp1ppp/2n2n2/2b1p3/2B1P3/2N2N2/PPPP1PPP/R1BQK2R w KQkq - 6 5');
        await tester.pumpWidget(
          app(
            GameScreen(start: const NewMatch(BotLevel.amateur), debugController: c),
            theme: theme,
            army: art,
            texture: tex,
          ),
        );
        await tester.pump(const Duration(seconds: 1));
        await precache(tester);
        await expectLater(find.byType(MaterialApp), matchesGoldenFile('out/$p$n.png'));
      });
    }
  }

  for (final tablet in [false, true]) {
    final p = tablet ? 'store_t' : 'store_';

    testWidgets('${p}04_learn', (tester) async {
      await screen(tester, tablet: tablet);
      await tester.pumpWidget(app(const LessonScreen(index: 2)));
      await tester.pump();
      await tester.tap(find.byType(FilledButton).last);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(seconds: 6));
      await tester.pump(const Duration(milliseconds: 600));
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('out/${p}04_learn.png'));
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('${p}05_puzzles', (tester) async {
      await screen(tester, tablet: tablet);
      final list = [
        for (final j in (jsonDecode(File('assets/content/puzzles.json').readAsStringSync()) as Map)['puzzles'] as List)
          Puzzle.fromJson(j)!,
      ];
      final i = list.indexWhere((p) => p.theme == 'mate2' && p.side == Side.white);
      await tester.pumpWidget(app(PuzzleScreen(puzzles: list, index: i)));
      await tester.pump(const Duration(milliseconds: 300));
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('out/${p}05_puzzles.png'));
    });

    for (final (n, tab, all) in [('06_packs', 0, false), ('07_boards', 1, true), ('08_stickers', 5, true)]) {
      testWidgets('$p$n', (tester) async {
        await screen(tester, tablet: tablet);
        final kv = MemoryKvStore();
        if (all) await kv.put('core.unlockAll', true);
        await tester.pumpWidget(app(const StylesScreen(), kv: kv));
        await tester.pump();
        final tabFinder = find.byType(Tab).at(tab);
        await tester.ensureVisible(tabFinder);
        await tester.pump(const Duration(milliseconds: 400));
        await tester.tap(tabFinder);
        for (var i = 0; i < 10; i++) {
          await tester.pump(const Duration(milliseconds: 60));
        }
        await precache(tester);
        await precache(tester);
        await expectLater(find.byType(MaterialApp), matchesGoldenFile('out/$p$n.png'));
      });
    }

    testWidgets('${p}09_duo', (tester) async {
      await screen(tester, tablet: tablet);
      final c = MatchController.duo(wait: (_) async {});
      await tester.runAsync(() async {
        await c.start();
        for (final m in ['e2e4', 'e7e5', 'g1f3', 'b8c6', 'f1c4']) {
          c.tapSquare(Square.fromName(m.substring(0, 2)));
          c.tapSquare(Square.fromName(m.substring(2)));
          await Future<void>.delayed(const Duration(milliseconds: 50));
        }
      });
      final tex = await tester.runAsync(() => loadTexture('walnut'));
      await tester.pumpWidget(
        app(
          GameScreen(start: const NewMatch(BotLevel.amateur, duo: true), debugController: c),
          theme: 'walnut',
          texture: tex,
        ),
      );
      await tester.pump(const Duration(seconds: 1));
      await precache(tester);
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('out/${p}09_duo.png'));
    });
  }
}
