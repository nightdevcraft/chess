@Tags(['golden'])
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io' show File;

import 'package:adaptive_nav/adaptive_nav.dart' show ChromePlacement;
import 'package:chess/app/env.dart';
import 'package:chess/app/nav/app_nav.dart';
import 'package:chess/app/nav/app_route.dart';
import 'package:chess/app/theme.dart';
import 'package:chess/core/storage/kv_store.dart';
import 'package:chess/features/board/board_painter.dart';
import 'package:chess/features/board/board_theme.dart';
import 'package:chess/features/board/board_view.dart';
import 'package:chess/features/board/fx_sprites.dart';
import 'package:chess/features/board/piece_art.dart';
import 'package:chess/features/content/tips.dart';
import 'package:chess/features/events/seasonal_events.dart';
import 'package:chess/features/game/engine_service.dart';
import 'package:chess/features/game/game_screen.dart';
import 'package:chess/features/game/match_controller.dart';
import 'package:chess/features/menu/menu_screen.dart';
import 'package:chess/features/progress/styles_screen.dart';
import 'package:chess/features/puzzles/puzzles_screen.dart';
import 'package:chess/features/tutorial/tutorial_screen.dart';
import 'package:chess_engine/chess_engine.dart' hide File;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../golden/duo_test.dart' show savedMatch;
import '../golden/foldables.dart';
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

  appStoreSlides();
}

// ---------------------------------------------------------------------------
// App Store и Mac App Store: те же сцены и подписи, что на слайдах RuStore
// (store/rustore_chess/*.jpg), во всех размерах Connect.
//
// Здесь — только кадры приложения, без оформления:
// store/appstore/_frames/<ru|en>/<устройство>/NN.png и manifest.json с
// подписями, цветами фона, стикерами и геометрией. Слайды из них собирает
// HTML + Playwright (tool/store_art/render.mjs): шрифты Unbounded и Onest,
// стикер, фон, рамка, системная колонка iPhone Duo.
//
// iPhone Duo снимается приложением целиком — с шеллом и позой Duo, как в
// test/golden/duo_test.dart: кнопки экрана стоят в системной колонке, как на
// устройстве. Часы, Wi-Fi и батарею (их рисует система) дорисовывает HTML.
//
// Не входят в обычный прогон (тег `appstore` пропускается в dart_test.yaml).
// Запуск: tool/make_screenshots.sh.
// ---------------------------------------------------------------------------

/// Устройство Connect: окно приложения в рамке (логические точки) и
/// плотность кадра. Размер слайда — в render.mjs.
final class ShotDevice {
  const ShotDevice(this.id, this.window, this.dpr, {this.landscape = false, this.duo});

  final String id;

  /// Окно приложения в рамке: в нём строится раскладка экрана.
  final Size window;
  final double dpr;

  /// Слайд как у планшета RuStore: текст слева, кадр справа.
  final bool landscape;

  /// Поза iPhone Duo: кадр — экран целиком, с системной колонкой.
  final DuoPose? duo;
}

const kShotDevices = [
  // iPhone 6.9": слайд 1206 × 2622, строка статуса срезана.
  ShotDevice('iphone', Size(402, 720), 3),
  // iPad 13": 2064 × 2752 и 2752 × 2064.
  ShotDevice('ipad', Size(744, 1000), 3),
  ShotDevice('ipad-landscape', Size(1280, 800), 2, landscape: true),
  // iPhone Duo: сложен 1398 × 2034 (внешний экран), раскрыт 2853 × 2007.
  ShotDevice('duo-folded', Size(466, 678), 3, duo: kDuoPoseOuterPortrait),
  ShotDevice('duo-unfolded', Size(951, 669), 3, landscape: true, duo: kDuoPoseInnerLandscape),
  // Mac (следующее обновление): 2880 × 1800.
  ShotDevice('mac', Size(1280, 800), 2, landscape: true),
];

/// Слайд: подписи (ru, en), тема фона, стикеры.
final class ShotSlide {
  const ShotSlide(this.n, this.theme, this.stickers, this.ru, this.en);

  final String n;
  final String theme;
  final List<String> stickers;

  /// (белая часть заголовка, акцентная часть, подзаголовок).
  final (String, String, String) ru;
  final (String, String, String) en;
}

/// Слайды 01–08 по мотивам RuStore, 09 и 10 показывают взятия в двух армиях.
const kShotSlides = [
  ShotSlide('01', 'night', ['01_hi'], ('Шахматы против', 'компьютера', 'Три уровня сложности.\nИграйте без интернета'),
      ('Chess against', 'the computer', 'Three difficulty levels.\nPlay without internet')),
  ShotSlide('02', 'forum', ['r1_ave'], ('Армия', 'Рима', 'Римляне против варваров —\nи бой при каждом взятии'),
      ('Army of', 'Rome', 'Romans against barbarians —\nand a battle at every capture')),
  ShotSlide('03', 'forest', ['f1_bullseye'], ('Армия', 'Леса', 'Эльфы против орков\nна лесной поляне'),
      ('Army of', 'the Forest', 'Elves against orcs\nin a forest glade')),
  ShotSlide('04', 'night', ['04_thinking'], ('Научитесь', 'с нуля', '10 уроков на живой доске.\nПодскажем, если застряли'),
      ('Learn', 'from scratch', '10 lessons on a live board.\nWe help if you get stuck')),
  ShotSlide('05', 'night', ['17_calc'], ('200 задач', 'на мат', 'Мат в 1, 2 и 3 хода\nи выигрыш материала'),
      ('200 mate', 'puzzles', 'Mate in 1, 2 and 3 moves\nand winning material')),
  ShotSlide('06', 'night', ['10_champion'], ('Коллекция', 'досок', 'Мрамор, малахит, стекло —\nоткрываются за победы'),
      ('Collection', 'of boards', 'Marble, malachite, glass —\nunlocked by wins')),
  ShotSlide('07', 'night', ['09_yay'], ('Стикеры', 'с героями', 'Собирайте и отправляйте\nдрузьям в Telegram'),
      ('Stickers', 'with heroes', 'Collect them and send\nto friends on Telegram')),
  ShotSlide('08', 'walnut', ['20_gg'], ('Играйте', 'вдвоём', 'На одном устройстве —\nдруг напротив друга'),
      ('Play', 'for two', 'On one device —\nfacing each other')),
  ShotSlide('09', 'forum', ['r7_charge'], ('Битва', 'за Рим', 'Римский легионер\nпротив варвара'),
      ('Battle', 'for Rome', 'A Roman legionary\nfaces a barbarian')),
  ShotSlide('10', 'forest', ['f7_smash'], ('Битва', 'в лесу', 'Эльфийский лучник\nпротив орка'),
      ('Forest', 'battle', 'An elven archer\nfaces an orc')),
];

// Пешка берёт слона. Для двух пешек игра пропускает анимацию боя.
const _battleFen = 'rn1qkb1r/ppp1pppp/5n2/3b4/4P3/2N5/PPP2PPP/R1BQKBNR w KQkq - 0 5';

Future<BoardTheme> _battleTheme(WidgetTester tester, String n) async {
  final (theme, army) = n == '09' ? ('forum', 'romans') : ('forest', 'elves');
  final base = await _theme(tester, theme, army: army);
  final fx = await tester.runAsync<FxSprites?>(loadFxSprites);
  return base.withCosmetics(fx: fx!);
}

Future<void> _battleFrame(WidgetTester tester, String n) async {
  final board = tester.widget<BoardView>(find.byType(BoardView));
  expect(board.onDrop!(Square.fromName('e4'), Square.fromName('d5')), isTrue);
  await tester.pump();
  // Снимаем сразу после удара, пока видны оба бойца, клинок и искры.
  final phase = kBattleHit + (n == '09' ? 0.012 : 0.025);
  await tester.pump(kBattleDuration * phase);
  final painter = tester
      .widgetList<CustomPaint>(find.byType(CustomPaint))
      .map((w) => w.painter)
      .whereType<BoardPainter>()
      .single;
  expect(painter.anim.battleT, closeTo(phase, 0.001));
}

const _frames = '../../store/appstore/_frames';

String _hex(Color c) => '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

Future<(Widget, Future<void> Function(WidgetTester)?)> _scene(WidgetTester tester, String n, String lang) async {
  Future<MatchController> fromFen(String fen, {HintChooser? hinter}) async {
    final c = MatchController.fromPosition(fen: fen, level: BotLevel.amateur, wait: (_) async {}, hinter: hinter ?? quickHint);
    await tester.runAsync(c.start);
    return c;
  }

  Future<void> Function(WidgetTester) tab(int i) => (tester) async {
    final tabFinder = find.byType(Tab).at(i);
    await tester.ensureVisible(tabFinder);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(tabFinder);
    for (var k = 0; k < 10; k++) {
      await tester.pump(const Duration(milliseconds: 60));
    }
  };

  switch (n) {
    case '01':
      final c = await fromFen(
        'r1bq1rk1/pppp1ppp/2n2n2/2b1p3/2B1P3/3P1N2/PPP2PPP/RNBQ1RK1 w - - 5 6',
        hinter: (g) async => g.parseUci('f3g5'),
      );
      await tester.runAsync(c.showHint);
      return (app(GameScreen(start: const NewMatch(BotLevel.amateur), debugController: c), lang: lang), null);
    case '02' || '03':
      final (theme, army) = n == '02' ? ('forum', 'romans') : ('forest', 'elves');
      final (art, tex) = (await tester.runAsync(() async => (await loadArmy(army), await loadTexture(theme))))!;
      final c = await fromFen('r1bqk2r/pppp1ppp/2n2n2/2b1p3/2B1P3/2N2N2/PPPP1PPP/R1BQK2R w KQkq - 6 5');
      return (
        app(GameScreen(start: const NewMatch(BotLevel.amateur), debugController: c), theme: theme, army: art, texture: tex, lang: lang),
        null,
      );
    case '09' || '10':
      final theme = await _battleTheme(tester, n);
      final c = MatchController.fromPosition(fen: _battleFen, level: BotLevel.amateur);
      await tester.runAsync(c.start);
      return (
        app(GameScreen(start: const NewMatch(BotLevel.amateur), debugController: c),
            boardTheme: theme, lang: lang),
        null,
      );
    case '04':
      return (
        app(const LessonScreen(index: 2), lang: lang),
        (WidgetTester tester) async {
          await tester.tap(find.byType(FilledButton).last);
          await tester.pump(const Duration(milliseconds: 300));
          await tester.pump(const Duration(seconds: 6));
          await tester.pump(const Duration(milliseconds: 600));
        },
      );
    case '05':
      final list = [
        for (final j in (jsonDecode(File('assets/content/puzzles.json').readAsStringSync()) as Map)['puzzles'] as List)
          Puzzle.fromJson(j)!,
      ];
      final i = list.indexWhere((p) => p.theme == 'mate2' && p.side == Side.white);
      return (app(PuzzleScreen(puzzles: list, index: i), lang: lang), null);
    case '06' || '07':
      final kv = MemoryKvStore();
      await kv.put('core.unlockAll', true);
      return (app(const StylesScreen(), kv: kv, lang: lang), tab(n == '06' ? 1 : 5));
    case '08':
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
      return (
        app(GameScreen(start: const NewMatch(BotLevel.amateur, duo: true), debugController: c), theme: 'walnut', texture: tex, lang: lang),
        null,
      );
  }
  throw ArgumentError(n);
}


/// ИИ для кадра 01 на Duo: подсказка — тот же ход, что на слайде RuStore.
class _HintEngine extends StubEngine {
  @override
  Future<NormalMove?> hint(ChessGame game) async => game.parseUci('f3g5');
}

/// Тема кадра, как её собрал бы `currentThemeProvider` в приложении.
Future<BoardTheme> _theme(WidgetTester tester, String id, {String? army}) async {
  final (art, tex) = (await tester.runAsync(() async => (army == null ? null : await loadArmy(army), await loadTexture(id))))!;
  final plain = loadThemes()[id]!.withTexture(tex);
  return art == null ? plain : plain.withCosmetics(pieceArt: art, battleArt: art);
}

/// Кадр Duo: приложение целиком в позе [pose], сцена [n] открыта так же, как
/// её открыл бы игрок, — из меню и шелла.
Future<void> _duoScene(WidgetTester tester, String n, String lang, DuoPose pose) async {
  pose.apply(tester, dpr: 3);
  KvStore kv = MemoryKvStore();
  EngineService engine = StubEngine();
  BoardTheme? theme;
  AppRoute? route;
  Future<void> Function()? after;

  Future<void> settle([int steps = 6]) async {
    for (var i = 0; i < steps; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  switch (n) {
    case '01':
      kv = await savedMatch(tester, fen: 'r1bq1rk1/pppp1ppp/2n2n2/2b1p3/2B1P3/3P1N2/PPP2PPP/RNBQ1RK1 w - - 5 6');
      engine = _HintEngine();
      route = const GameRoute(ResumeMatch());
      after = () async {
        await tester.tap(find.byIcon(Icons.lightbulb_outline_rounded).first);
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
        // Первая подсказка открывает стикер — его тост уходит за 2,8 с.
        await settle(14);
      };
    case '02' || '03':
      kv = await savedMatch(tester, fen: 'r1bqk2r/pppp1ppp/2n2n2/2b1p3/2B1P3/2N2N2/PPPP1PPP/R1BQK2R w KQkq - 6 5');
      theme = n == '02' ? await _theme(tester, 'forum', army: 'romans') : await _theme(tester, 'forest', army: 'elves');
      route = const GameRoute(ResumeMatch());
    case '09' || '10':
      kv = await savedMatch(tester, fen: _battleFen);
      theme = await _battleTheme(tester, n);
      route = const GameRoute(ResumeMatch());
    case '04':
      route = const LessonRoute(2);
      after = () async {
        await tester.tap(find.byType(FilledButton).last);
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump(const Duration(seconds: 6));
        await tester.pump(const Duration(milliseconds: 600));
      };
    case '05':
      final list = [
        for (final j in (jsonDecode(File('assets/content/puzzles.json').readAsStringSync()) as Map)['puzzles'] as List)
          Puzzle.fromJson(j)!,
      ];
      route = PuzzleRoute(list.indexWhere((p) => p.theme == 'mate2' && p.side == Side.white));
    case '06' || '07':
      await kv.put('core.unlockAll', true);
      after = () async {
        unawaited(navOf(tester.element(find.byType(HomeScreen))).open(AppBranch.styles));
        await settle();
        final tabFinder = find.byType(Tab).at(n == '06' ? 1 : 5);
        await tester.ensureVisible(tabFinder);
        await tester.pump(const Duration(milliseconds: 400));
        await tester.tap(tabFinder);
        await settle(4);
      };
    case '08':
      final c = MatchController.duo(wait: (_) async {});
      await tester.runAsync(() async {
        await c.start();
        for (final m in ['e2e4', 'e7e5', 'g1f3', 'b8c6', 'f1c4']) {
          c.tapSquare(Square.fromName(m.substring(0, 2)));
          c.tapSquare(Square.fromName(m.substring(2)));
          await Future<void>.delayed(const Duration(milliseconds: 50));
        }
      });
      await kv.put('match.duo', jsonEncode(c.toJson()));
      c.dispose();
      theme = await _theme(tester, 'walnut');
      route = const GameRoute(ResumeMatch(duo: true));
  }
  await tester.pumpWidget(
    pose.wrap(
      shell(
        kv: kv,
        lang: lang,
        engine: engine,
        overrides: [if (theme != null) currentThemeProvider.overrideWithValue(theme)],
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 400));
  if (route != null) {
    unawaited(delegateOf(tester).push(route));
    await settle();
  }
  if (after != null) await after();
  // Списки (задачи и др.) грузятся из ассетов вне часов теста.
  for (var i = 0; i < 10; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await settle(2);
    if (find.byType(CircularProgressIndicator).evaluate().isEmpty) break;
  }
}

Future<void> _precache(WidgetTester tester) async {
  for (var i = 0; i < 2; i++) {
    await tester.runAsync(() async {
      for (final e in find.byType(Image).evaluate()) {
        await precacheImage((e.widget as Image).image, e);
      }
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await tester.pump(const Duration(milliseconds: 300));
  }
}

void appStoreSlides() => group('appstore', _appStoreSlides);

void _appStoreSlides() {
  setUpAll(() {
    tipClock = () => DateTime(2026, 10, 4);
    debugBoardClock = () => DateTime(2026, 10, 4);
    debugDevToolsOverride = false;
  });

  // Подписи, цвета и геометрия — для render.mjs. Один источник: этот файл.
  test('appstore manifest', () {
    final themes = loadThemes();
    final manifest = {
      'devices': [
        for (final d in kShotDevices)
          {
            'id': d.id,
            'window': [d.window.width, d.window.height],
            'dpr': d.dpr,
            'landscape': d.landscape,
            if (d.duo case final pose?)
              'duo': {
                'column': pose.system.verticalBar == ChromePlacement.left ? 'left' : 'right',
                'status': [pose.system.statusArea!.left, pose.system.statusArea!.top, pose.system.statusArea!.right, pose.system.statusArea!.bottom],
                'folded': d.id == 'duo-folded',
              },
          },
      ],
      'slides': [
        for (final s in kShotSlides)
          {
            'n': s.n,
            'background': _hex(themes[s.theme]!.background),
            'stickers': [for (final id in s.stickers) 'assets/stickers/$id.webp'],
            'ru': [s.ru.$1, s.ru.$2, s.ru.$3],
            'en': [s.en.$1, s.en.$2, s.en.$3],
          },
      ],
      'accent': '#F2B35B',
    };
    // Голден-пути — от файла теста, File — от папки приложения.
    File('store/appstore/_frames/manifest.json')
      ..createSync(recursive: true)
      ..writeAsStringSync(const JsonEncoder.withIndent('  ').convert(manifest));
  }, tags: ['appstore']);

  // Доска с фигурами для заголовка App Store, поиска и экрана запуска.
  testWidgets('appstore art board', (tester) async {
    tester.view.physicalSize = const Size(760, 1100) * 4;
    tester.view.devicePixelRatio = 4;
    addTearDown(tester.view.reset);
    final c = MatchController.fromPosition(
      fen: 'r1bq1rk1/pppp1ppp/2n2n2/2b1p3/2B1P3/3P1N2/PPP2PPP/RNBQ1RK1 w - - 5 6',
      level: BotLevel.amateur,
      wait: (_) async {},
    );
    await tester.runAsync(c.start);
    await tester.pumpWidget(app(GameScreen(start: const NewMatch(BotLevel.amateur), debugController: c)));
    await tester.pump(const Duration(seconds: 1));
    // Кадр целиком, доску из него вырезает render.mjs по этому прямоугольнику.
    final r = tester.getRect(find.byType(BoardView).first);
    File('store/appstore/_frames/art/board.json')
      ..createSync(recursive: true)
      ..writeAsStringSync(jsonEncode({'dpr': 4, 'rect': [r.left, r.top, r.width, r.height]}));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('$_frames/art/board.png'));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
  }, tags: ['appstore']);

  for (final device in kShotDevices) {
    for (final lang in ['ru', 'en']) {
      for (final slide in kShotSlides) {
        testWidgets('appstore $lang ${device.id} ${slide.n}', (tester) async {
          eventClock = () => DateTime(2026, 10, 4);
          if (device.duo case final pose?) {
            await _duoScene(tester, slide.n, lang, pose);
          } else {
            tester.view.physicalSize = device.window * device.dpr;
            tester.view.devicePixelRatio = device.dpr;
            addTearDown(tester.view.reset);
            final (screen, after) = await _scene(tester, slide.n, lang);
            await tester.pumpWidget(screen);
            await tester.pump();
            if (after != null) await after(tester);
          }
          await tester.pump(const Duration(seconds: 1));
          await _precache(tester);
          if (slide.n == '09' || slide.n == '10') await _battleFrame(tester, slide.n);
          await expectLater(
            find.byType(MaterialApp),
            matchesGoldenFile('$_frames/$lang/${device.id}/${slide.n}.png'),
          );
          await tester.pumpWidget(const SizedBox());
          await tester.pump(const Duration(seconds: 10));
        }, tags: ['appstore'], variant: device.duo == null ? const DefaultTestVariant() : TargetPlatformVariant.only(TargetPlatform.iOS));
      }
    }
  }
}
