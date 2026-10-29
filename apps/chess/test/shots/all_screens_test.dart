@Tags(['golden'])
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io' show File;

import 'package:chess/app/nav/app_route.dart';
import 'package:chess/features/board/piece_art.dart';
import 'package:chess/features/events/event_card.dart';
import 'package:chess/features/events/seasonal_events.dart';
import 'package:chess/features/game/game_screen.dart';
import 'package:chess/features/game/match_controller.dart';
import 'package:chess/features/game/side_draw.dart';
import 'package:chess/features/menu/menu_screen.dart';
import 'package:chess/features/progress/styles_screen.dart';
import 'package:chess/features/puzzles/puzzles_screen.dart';
import 'package:chess/features/tutorial/tutorial_screen.dart';
import 'package:chess_engine/chess_engine.dart' hide File;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../golden/harness.dart';

/// Снимки всех экранов для аудита глазами:
/// `flutter test --update-goldens test/shots`.
void main() {
  setUpAll(loadFonts);
  // Снимки — вне ивентов; ивенты снимаются отдельно со своей датой.
  setUp(() => eventClock = () => DateTime(2026, 10, 4));

  Future<void> size(WidgetTester tester, Size s) async {
    tester.view.physicalSize = s * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
  }

  const phone = Size(390, 844);
  const small = Size(360, 640);
  const tablet = Size(1180, 820);
  const tabletPortrait = Size(820, 1180);

  for (final (name, s) in [('phone', phone), ('tablet', tablet)]) {
    for (final (section, branch) in const [
      ('home', AppBranch.play),
      ('tutorial', AppBranch.tutorial),
      ('puzzles', AppBranch.puzzles),
      ('tournament', AppBranch.tournament),
      ('styles', AppBranch.styles),
      ('stats', AppBranch.stats),
      ('rules', AppBranch.rules),
      ('settings', AppBranch.settings),
    ]) {
      testWidgets('${name}_$section', (tester) async {
        await size(tester, s);
        await tester.pumpWidget(shell());
        await tester.pump();
        if (branch != AppBranch.play) unawaited(delegateOf(tester).goBranch(branch));
        for (var i = 0; i < 8; i++) {
          await tester.pump(const Duration(milliseconds: 60));
        }
        await expectLater(find.byType(MaterialApp), matchesGoldenFile('out/${name}_$section.png'));
      });
    }
  }

  for (var tab = 0; tab < 6; tab++) {
    testWidgets('styles_tab_$tab', (tester) async {
      await size(tester, phone);
      await tester.pumpWidget(app(const StylesScreen()));
      await tester.pump();
      // У «Коллекции» свой TabController — вкладку выбираем нажатием.
      final tabFinder = find.byType(Tab).at(tab);
      // Превью следов и побед анимируются бесконечно — без pumpAndSettle.
      await tester.ensureVisible(tabFinder);
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(tabFinder);
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 60));
      }
      await tester.runAsync(() async {
        for (final e in find.byType(Image).evaluate()) {
          await precacheImage((e.widget as Image).image, e);
        }
      });
      await tester.pump();
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('out/styles_tab_$tab.png'));
    });
  }

  Future<MatchController> fromFen(WidgetTester tester, String fen, {BotLevel level = BotLevel.amateur}) async {
    final c = MatchController.fromPosition(fen: fen, level: level, wait: (_) async {});
    await tester.runAsync(c.start);
    return c;
  }

  // Игрок чёрными, шах чёрному королю, светлая тема.
  // Игрок чёрными (доска перевёрнута), шах чёрному королю (Сf7+), светлая тема.
  testWidgets('game_black_check_sakura', (tester) async {
    await size(tester, phone);
    final c = await fromFen(tester, 'r1bqkbnr/pppp1Bpp/2n5/4p3/4P3/8/PPPP1PPP/RNBQK1NR b KQkq - 0 3');
    await tester.pumpWidget(app(GameScreen(start: const NewMatch(BotLevel.amateur), debugController: c), theme: 'sakura'));
    await tester.pump(const Duration(seconds: 1));
    await expectLater(find.byType(GameScreen), matchesGoldenFile('out/game_black_check_sakura.png'));
  });

  testWidgets('game_promotion', (tester) async {
    await size(tester, phone);
    final c = await fromFen(tester, '8/P6k/8/8/8/8/8/K7 w - - 0 1');
    c.tapSquare(Square.fromName('a7'));
    c.tapSquare(Square.fromName('a8'));
    await tester.pumpWidget(app(GameScreen(start: const NewMatch(BotLevel.amateur), debugController: c)));
    await tester.pump(const Duration(seconds: 1));
    await expectLater(find.byType(GameScreen), matchesGoldenFile('out/game_promotion.png'));
  });

  testWidgets('game_hint_ocean', (tester) async {
    await size(tester, phone);
    final c = MatchController.fromPosition(
      fen: midgameFen(),
      level: BotLevel.amateur,
      wait: (_) async {},
      hinter: (g) async => g.parseUci('f3g5'),
    );
    await tester.runAsync(() async {
      await c.start();
      await c.showHint();
    });
    await tester.pumpWidget(app(GameScreen(start: const NewMatch(BotLevel.amateur), debugController: c), theme: 'ocean'));
    await tester.pump(const Duration(seconds: 1));
    await expectLater(find.byType(GameScreen), matchesGoldenFile('out/game_hint_ocean.png'));
  });

  testWidgets('game_small_phone', (tester) async {
    await size(tester, small);
    final c = await fromFen(tester, midgameFen());
    await tester.pumpWidget(app(GameScreen(start: const NewMatch(BotLevel.amateur), debugController: c), theme: 'courtyard'));
    await tester.pump(const Duration(seconds: 1));
    await expectLater(find.byType(GameScreen), matchesGoldenFile('out/game_small_phone.png'));
  });

  testWidgets('game_tablet_portrait_neon', (tester) async {
    await size(tester, tabletPortrait);
    final c = await fromFen(tester, midgameFen());
    await tester.pumpWidget(app(GameScreen(start: const NewMatch(BotLevel.master), debugController: c), theme: 'neon'));
    await tester.pump(const Duration(seconds: 1));
    await expectLater(find.byType(GameScreen), matchesGoldenFile('out/game_tablet_portrait_neon.png'));
  });

  testWidgets('game_duo_tablet', (tester) async {
    await size(tester, tablet);
    final c = MatchController.duo(wait: (_) async {});
    await tester.runAsync(() async {
      await c.start();
      c.tapSquare(Square.fromName('e2'));
      c.tapSquare(Square.fromName('e4'));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pumpWidget(app(GameScreen(start: const NewMatch(BotLevel.amateur, duo: true), debugController: c), theme: 'walnut'));
    await tester.pump(const Duration(seconds: 1));
    await expectLater(find.byType(GameScreen), matchesGoldenFile('out/game_duo_tablet.png'));
  });

  // Вдвоём на телефоне: ход чёрных, доска не перевёрнута, панель чёрных сверху вверх ногами.
  testWidgets('game_duo_phone_black', (tester) async {
    await size(tester, phone);
    final c = MatchController.duo(wait: (_) async {});
    await tester.runAsync(() async {
      await c.start();
      c.tapSquare(Square.fromName('e2'));
      c.tapSquare(Square.fromName('e4'));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pumpWidget(app(GameScreen(start: const NewMatch(BotLevel.amateur, duo: true), debugController: c), theme: 'walnut'));
    await tester.pump(const Duration(seconds: 1));
    await expectLater(find.byType(GameScreen), matchesGoldenFile('out/game_duo_phone_black.png'));
  });

  testWidgets('game_english', (tester) async {
    await size(tester, phone);
    final c = await fromFen(tester, midgameFen());
    await tester.pumpWidget(app(GameScreen(start: const NewMatch(BotLevel.amateur), debugController: c), lang: 'en'));
    await tester.pump(const Duration(seconds: 1));
    await expectLater(find.byType(GameScreen), matchesGoldenFile('out/game_english.png'));
  });

  for (final (name, s, lesson) in [('lesson_rook', phone, 1), ('lesson_knight_tablet', tablet, 5)]) {
    testWidgets(name, (tester) async {
      await size(tester, s);
      await tester.pumpWidget(app(LessonScreen(index: lesson)));
      await tester.pump(const Duration(milliseconds: 300));
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('out/$name.png'));
    });
  }

  testWidgets('lesson_task_rook', (tester) async {
    await size(tester, phone);
    await tester.pumpWidget(app(const LessonScreen(index: 1)));
    await tester.pump();
    // Третий шаг урока о ладье — задание.
    for (var i = 0; i < 2; i++) {
      await tester.tap(find.byType(FilledButton).last);
      await tester.pump(const Duration(milliseconds: 300));
    }
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('out/lesson_task_rook.png'));
  });

  List<Puzzle> puzzles() => [
        for (final j in (jsonDecode(File('assets/content/puzzles.json').readAsStringSync()) as Map)['puzzles'] as List)
          Puzzle.fromJson(j)!,
      ];

  for (final (name, s, theme, black) in [('puzzle_mate2', phone, 'mate2', false), ('puzzle_black_tablet', tablet, 'material', true)]) {
    testWidgets(name, (tester) async {
      await size(tester, s);
      final list = puzzles();
      final i = list.indexWhere((p) => p.theme == theme && (p.side == Side.black) == black);
      await tester.pumpWidget(app(PuzzleScreen(puzzles: list, index: i)));
      await tester.pump(const Duration(milliseconds: 300));
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('out/$name.png'));
    });
  }

  // Армии фигур на доске: телефон (в размере реальной клетки) и планшет.
  for (final (army, s, theme) in [
    ('elves', phone, 'night'),
    ('romans', phone, 'walnut'),
    ('staunton', tablet, 'courtyard'),
    ('marble', phone, 'ocean'),
  ]) {
    testWidgets('army_$army', (tester) async {
      await size(tester, s);
      final art = await tester.runAsync(() => loadArmy(army));
      expect(art, isNotNull);
      final c = await fromFen(tester, midgameFen());
      await tester.pumpWidget(app(GameScreen(start: const NewMatch(BotLevel.amateur), debugController: c), theme: theme, army: art));
      await tester.pump(const Duration(seconds: 1));
      await expectLater(find.byType(GameScreen), matchesGoldenFile('out/army_$army.png'));
    });
  }

  // Текстурные доски с армией персонажей.
  for (final (theme, army) in [
    ('marble', 'romans'),
    ('malachite', 'elves'),
    ('walnut', 'romans'),
    ('desert', 'elves'),
    ('courtyard', 'romans'),
    ('ice', 'elves'),
  ]) {
    testWidgets('board_$theme', (tester) async {
      await size(tester, phone);
      final (art, tex) = (await tester.runAsync(() async => (await loadArmy(army), await loadTexture(theme))))!;
      expect(tex, isNotNull);
      final c = await fromFen(tester, midgameFen());
      await tester.pumpWidget(
        app(GameScreen(start: const NewMatch(BotLevel.amateur), debugController: c), theme: theme, army: art, texture: tex),
      );
      await tester.pump(const Duration(seconds: 1));
      await expectLater(find.byType(GameScreen), matchesGoldenFile('out/board_$theme.png'));
    });
  }

  group('ивенты', () {
    testWidgets('event_menu_halloween', (tester) async {
      eventClock = () => DateTime(2026, 10, 28, 19);
      await size(tester, phone);
      await tester.pumpWidget(app(const MenuScreen(), theme: 'halloween'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(EventCard), findsOneWidget);
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('out/event_menu_halloween.png'));
    });

    testWidgets('event_dialog_newyear', (tester) async {
      eventClock = () => DateTime(2026, 12, 28, 19);
      await size(tester, phone);
      await tester.pumpWidget(app(const MenuScreen(), theme: 'winter'));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.byType(EventCard));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('out/event_dialog_newyear.png'));
    });

    testWidgets('event_tablet_halloween_en', (tester) async {
      eventClock = () => DateTime(2026, 10, 31, 19);
      await size(tester, tablet);
      await tester.pumpWidget(shell(lang: 'en'));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(EventCard), findsOneWidget);
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('out/event_tablet_halloween_en.png'));
    });

    for (final theme in ['halloween', 'winter']) {
      testWidgets('game_$theme', (tester) async {
        await size(tester, phone);
        final c = await fromFen(tester, midgameFen());
        await tester.pumpWidget(app(GameScreen(start: const NewMatch(BotLevel.amateur), debugController: c), theme: theme));
        await tester.pump(const Duration(seconds: 1));
        await expectLater(find.byType(GameScreen), matchesGoldenFile('out/game_$theme.png'));
      });
    }
  });

  testWidgets('side_draw', (tester) async {
    await size(tester, phone);
    await tester.pumpWidget(app(Scaffold(body: SideDraw(whiteLeft: false, onDone: (_) {}))));
    await tester.pump();
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('out/side_draw.png'));
    await tester.tap(find.byKey(const ValueKey('hand1')));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('out/side_draw_open.png'));
  });

  for (final (name, r) in [
    ('result_mate_win', const GameResult(GameEnd.checkmate, winner: Side.white)),
    ('result_stalemate', const GameResult(GameEnd.stalemate)),
  ]) {
    testWidgets(name, (tester) async {
      await size(tester, phone);
      await tester.pumpWidget(app(Scaffold(
        body: GameResultSheet(result: r, won: r.winner == Side.white, level: BotLevel.master, streak: 3, tipSeed: 1),
      )));
      await tester.pump(const Duration(milliseconds: 300));
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('out/$name.png'));
    });
  }
}
