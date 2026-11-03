@Tags(['golden'])
library;

import 'dart:convert';
import 'dart:io' show File;

import 'package:chess/core/storage/kv_store.dart';
import 'package:chess/features/board/board_theme.dart';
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

  appStoreSlides();
}

// ---------------------------------------------------------------------------
// App Store и Mac App Store: те же сцены, подписи и оформление, что на
// слайдах RuStore (store/rustore_chess/*.jpg), во всех размерах Connect.
// Исходников слайдов RuStore нет — подписи переписаны с JPG, оформление
// повторено по ним: фон цвета темы, заголовок (вторая строка — акцентом),
// подзаголовок, стикер, кадр приложения в скруглённой рамке.
//
// Не входят в обычный прогон (тег `appstore` пропускается в dart_test.yaml).
// Запуск: tool/make_screenshots.sh → store/appstore/<ru|en>/<устройство>/NN.png.
// ---------------------------------------------------------------------------

/// Устройство Connect: холст слайда в логических точках и плотность (холст ×
/// плотность = размер Connect), раскладка слайда и окно приложения в рамке.
final class ShotDevice {
  const ShotDevice(this.id, this.canvas, this.dpr, this.appWindow, {this.landscape = false});

  final String id;
  final Size canvas;
  final double dpr;

  /// Окно приложения в рамке: в нём строится раскладка экрана.
  final Size appWindow;

  /// Слайд как у планшета RuStore: текст слева, кадр справа.
  final bool landscape;
}

const kShotDevices = [
  // iPhone 6.9": 1206 × 2622.
  ShotDevice('iphone', Size(402, 874), 3, Size(402, 720)),
  // iPad 13": 2064 × 2752 и 2752 × 2064.
  ShotDevice('ipad', Size(1032, 1376), 2, Size(744, 1000)),
  ShotDevice('ipad-landscape', Size(1376, 1032), 2, Size(1280, 800), landscape: true),
  // iPhone Duo: сложен 1398 × 2034 (внешний экран), раскрыт 2853 × 2007.
  ShotDevice('duo-folded', Size(466, 678), 3, Size(466, 640)),
  ShotDevice('duo-unfolded', Size(951, 669), 3, Size(1280, 800), landscape: true),
  // Mac: 2880 × 1800.
  ShotDevice('mac', Size(1440, 900), 2, Size(1280, 800), landscape: true),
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

/// Подписи RuStore — дословно с `store/rustore_chess/NN_*.jpg`; английские —
/// перевод.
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
];

/// Экран приложения для слайда [n]: сцена та же, что у кадра RuStore. [after]
/// — действие после первого кадра (вкладка, шаг урока).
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

/// Слайд в духе RuStore: фон темы с мягким градиентом, заголовок Onest (вторая
/// часть — акцентом), подзаголовок, стикер и кадр приложения в рамке.
class _Slide extends StatelessWidget {
  const _Slide({required this.device, required this.slide, required this.lang, required this.theme, required this.screen});

  final ShotDevice device;
  final ShotSlide slide;
  final String lang;
  final BoardTheme theme;
  final Widget screen;

  @override
  Widget build(BuildContext context) {
    final c = device.canvas;
    final (white, accent, sub) = lang == 'ru' ? slide.ru : slide.en;
    // Акцент заголовка на всех слайдах RuStore один — оранжевый «Ночи».
    const themes0Accent = Color(0xFFF2B35B);
    final unit = device.landscape ? c.height / 720 : c.width / 390;
    final title = Text.rich(
      TextSpan(
        children: [
          TextSpan(text: '$white\n'),
          TextSpan(text: accent, style: TextStyle(color: themes0Accent)),
        ],
      ),
      style: TextStyle(fontFamily: 'Onest', fontWeight: FontWeight.w800, fontSize: (device.landscape ? 44 : 33) * unit, height: 1.1, color: Colors.white),
    );
    final subtitle = Text(
      sub,
      style: TextStyle(fontFamily: 'Onest', fontWeight: FontWeight.w500, fontSize: (device.landscape ? 17 : 14.5) * unit, height: 1.35, color: const Color(0xFFC9CCD8)),
    );
    final stickers = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final s in slide.stickers)
          Image.asset('assets/stickers/$s.webp', height: (device.landscape ? 170 : 110) * unit, fit: BoxFit.contain),
      ],
    );
    final w = device.appWindow;
    final frameW = device.landscape ? c.width * 0.6 : c.width * 0.84;
    final scale = frameW / w.width;
    final frame = Container(
      width: frameW,
      height: w.height * scale,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22 * unit),
        border: Border.all(color: Colors.white.withValues(alpha: 0.10), width: 1.2 * unit),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.45), blurRadius: 40 * unit, offset: Offset(0, 12 * unit))],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(21 * unit),
        child: FittedBox(
          fit: BoxFit.fill,
          child: SizedBox.fromSize(
            size: w,
            child: MediaQuery(data: MediaQueryData(size: w, devicePixelRatio: device.dpr), child: screen),
          ),
        ),
      ),
    );
    final bg = BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [theme.background, Color.lerp(theme.background, Colors.white, 0.10)!],
      ),
    );
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Container(
        width: c.width,
        height: c.height,
        decoration: bg,
        child: device.landscape
            ? Stack(
                children: [
                  Positioned(
                    left: c.width * 0.045,
                    top: c.height * 0.08,
                    width: c.width * 0.3,
                    bottom: c.height * 0.08,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        stickers,
                        const Spacer(),
                        title,
                        SizedBox(height: 14 * unit),
                        subtitle,
                        SizedBox(height: 40 * unit),
                      ],
                    ),
                  ),
                  Positioned(right: c.width * 0.045, top: (c.height - w.height * scale) / 2, child: frame),
                ],
              )
            : Stack(
                children: [
                  Positioned(
                    left: 24 * unit,
                    top: 44 * unit,
                    right: 24 * unit,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [title, SizedBox(height: 12 * unit), subtitle],
                          ),
                        ),
                        stickers,
                      ],
                    ),
                  ),
                  Positioned(left: (c.width - frameW) / 2, top: c.height * 0.36, child: frame),
                ],
              ),
      ),
    );
  }
}

void appStoreSlides() {
  final themes = loadThemes();
  for (final device in kShotDevices) {
    for (final lang in ['ru', 'en']) {
      for (final slide in kShotSlides) {
        testWidgets('appstore $lang ${device.id} ${slide.n}', (tester) async {
          eventClock = () => DateTime(2026, 10, 4);
          tester.view.physicalSize = device.canvas * device.dpr;
          tester.view.devicePixelRatio = device.dpr;
          addTearDown(tester.view.reset);
          final (screen, after) = await _scene(tester, slide.n, lang);
          await tester.pumpWidget(
            _Slide(device: device, slide: slide, lang: lang, theme: themes[slide.theme]!, screen: screen),
          );
          await tester.pump();
          if (after != null) await after(tester);
          await tester.pump(const Duration(seconds: 1));
          for (var i = 0; i < 2; i++) {
            await tester.runAsync(() async {
              for (final e in find.byType(Image).evaluate()) {
                await precacheImage((e.widget as Image).image, e);
              }
              await Future<void>.delayed(const Duration(milliseconds: 200));
            });
            await tester.pump(const Duration(milliseconds: 300));
          }
          await expectLater(
            find.byType(_Slide),
            matchesGoldenFile('../../store/appstore/$lang/${device.id}/${slide.n}.png'),
          );
          await tester.pumpWidget(const SizedBox());
          await tester.pump(const Duration(seconds: 10));
        }, tags: ['appstore']);
      }
    }
  }
}
