@Tags(['golden'])
library;

import 'dart:async';
import 'dart:convert';

import 'package:chess/app/env.dart';
import 'package:chess/app/nav/app_route.dart';
import 'package:chess/core/storage/kv_store.dart';
import 'package:chess/features/board/board_painter.dart';
import 'package:chess/features/content/tips.dart';
import 'package:chess/features/events/seasonal_events.dart';
import 'package:chess/features/game/game_screen.dart';
import 'package:chess/features/game/match_controller.dart';
import 'package:chess/features/menu/menu_screen.dart';
import 'package:chess/features/progress/pack_list.dart';
import 'package:chess/features/progress/styles_catalog.dart';
import 'package:chess/features/progress/styles_screen.dart';
import 'package:chess_engine/chess_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'foldables.dart';
import 'harness.dart';

/// Сохранённая партия [fen] под ключом [key] (`match.current` — против
/// компьютера, `match.duo` — вдвоём). ИИ не вызывается: ход за человеком.
Future<KvStore> savedMatch(WidgetTester tester, {String? fen, bool duo = false}) async {
  final kv = MemoryKvStore();
  final c = duo
      ? MatchController.duo(wait: (_) async {})
      : MatchController.fromPosition(fen: fen ?? midgameFen(), level: BotLevel.amateur, wait: (_) async {});
  await tester.runAsync(c.start);
  await kv.put(duo ? 'match.duo' : 'match.current', jsonEncode(c.toJson()));
  c.dispose();
  return kv;
}

/// Довести переход iOS: он длиннее одного кадра.
Future<void> settle(WidgetTester tester, [int steps = 4]) async {
  for (var i = 0; i < steps; i++) {
    await tester.pump(const Duration(milliseconds: 300));
  }
}

/// Мат в один ход: белые играют Фh5:f7.
const kMateInOne = 'r1bqkb1r/pppp1ppp/2n2n2/4p2Q/2B1P3/8/PPPP1PPP/RNB1K1NR w KQkq - 4 4';

/// Белая пешка на e7 — превращение следующим ходом.
const kPromotion = '7k/4P3/8/8/8/8/8/4K3 w - - 0 1';

/// iPhone Duo во всех позах, приложение целиком, платформа iOS, с тем, что
/// сообщил бы adaptive_nav_ios: сторона колонки, статус-зона. Эталоны — меню
/// и партия; диалоги и листы открываются в каждой позе: любое переполнение
/// — ошибка теста. Самые высокие из них снимаются на внешнем экране в
/// альбоме (466 pt по высоте).
void main() {
  setUpAll(() async {
    tipClock = () => DateTime(2026, 10, 4);
    eventClock = () => DateTime(2026, 10, 4);
    debugBoardClock = () => DateTime(2026, 10, 4);
    debugResultTipSeed = 1;
    debugDevToolsOverride = false;
    await loadFonts();
  });
  tearDownAll(() {
    tipClock = DateTime.now;
    eventClock = DateTime.now;
    debugBoardClock = DateTime.now;
    debugResultTipSeed = null;
    debugDevToolsOverride = null;
  });

  final ios = TargetPlatformVariant.only(TargetPlatform.iOS);

  for (final pose in kDuoPoses) {
    final low = pose.id == kDuoPoseOuterLandscapeLeft.id;

    Future<void> shot(String screen) =>
        expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/duo/${pose.id}_$screen.png'));

    Future<void> open(WidgetTester tester, {KvStore? kv}) async {
      pose.apply(tester);
      await tester.pumpWidget(pose.wrap(shell(kv: kv)));
      await tester.pump(const Duration(milliseconds: 400));
    }

    Future<void> game(WidgetTester tester, KvStore kv, {bool duo = false}) async {
      await open(tester, kv: kv);
      unawaited(delegateOf(tester).push(GameRoute(ResumeMatch(duo: duo))));
      await settle(tester, 6);
    }

    /// Партия прямо из контроллера: для итога и превращения.
    Future<MatchController> direct(WidgetTester tester, String fen) async {
      pose.apply(tester);
      final c = MatchController.fromPosition(fen: fen, level: BotLevel.amateur, wait: (_) async {});
      await tester.runAsync(c.start);
      // Без частиц победы: эталон итога не зависит от кадра анимации.
      final kv = MemoryKvStore()..put('core.reduceMotion', true);
      await tester.pumpWidget(
        pose.wrap(app(GameScreen(start: const NewMatch(BotLevel.amateur), debugController: c), kv: kv)),
      );
      await tester.pump(const Duration(milliseconds: 400));
      return c;
    }

    group(pose.name, () {
      testWidgets('главный экран', (tester) async {
        await open(tester);
        await shot('menu');
      }, variant: ios);

      testWidgets('партия', (tester) async {
        await game(tester, await savedMatch(tester));
        await shot('game');
      }, variant: ios);

      testWidgets('вдвоём: доска не переворачивается', (tester) async {
        await game(tester, await savedMatch(tester, duo: true), duo: true);
        await shot('game_duo');
      }, variant: ios);

      testWidgets('выбор уровня', (tester) async {
        await open(tester);
        if (find.byType(MenuScreen).evaluate().isEmpty) return; // широкая раскладка: выбор на экране
        await tester.tap(find.text('Играть').first);
        await settle(tester, 2);
        expect(tester.takeException(), isNull);
      }, variant: ios);

      testWidgets('меню партии', (tester) async {
        await game(tester, await savedMatch(tester));
        await tester.tap(find.byTooltip('Меню партии').first);
        await settle(tester, 2);
        expect(tester.takeException(), isNull);
      }, variant: ios);

      testWidgets('сдача', (tester) async {
        await game(tester, await savedMatch(tester));
        await tester.tap(find.byTooltip('Меню партии').first);
        await settle(tester, 2);
        // В низком окне меню прокручивается: «Сдаться» — внизу.
        await tester.ensureVisible(find.text('Сдаться'));
        await tester.pump();
        await tester.tap(find.text('Сдаться'));
        await settle(tester, 2);
        expect(find.byType(AlertDialog), findsOneWidget);
        expect(tester.takeException(), isNull);
      }, variant: ios);

      testWidgets('жребий цвета', (tester) async {
        await open(tester);
        unawaited(delegateOf(tester).push(const GameRoute(NewMatch(BotLevel.amateur))));
        await settle(tester, 4);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 10));
      }, variant: ios);

      testWidgets('урок и задача', (tester) async {
        await open(tester);
        unawaited(delegateOf(tester).push(const LessonRoute(0)));
        await settle(tester, 4);
        expect(tester.takeException(), isNull);
        unawaited(delegateOf(tester).push(const PuzzleRoute(0)));
        await settle(tester, 4);
        expect(tester.takeException(), isNull);
      }, variant: ios);

      testWidgets('конец партии', (tester) async {
        final c = await direct(tester, kMateInOne);
        c.tapSquare(Square.fromName('h5'));
        await tester.pump();
        c.tapSquare(Square.fromName('f7'));
        await settle(tester, 16);
        expect(c.value.isOver, isTrue);
        if (low) await shot('result');
        // Таймеры итога (тосты, показ листа) — довести до конца.
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 10));
      }, variant: ios);

      testWidgets('превращение пешки', (tester) async {
        final c = await direct(tester, kPromotion);
        c.tapSquare(Square.fromName('e7'));
        await tester.pump();
        c.tapSquare(Square.fromName('e8'));
        await settle(tester, 4);
        expect(c.value.promotion, isNotNull);
        if (low) await shot('promotion');
      }, variant: ios);

      testWidgets('открытие набора', (tester) async {
        await open(tester);
        unawaited(showPackSheet(tester.element(find.byType(Navigator).last), kPacks.first));
        await settle(tester, 3);
        expect(tester.takeException(), isNull);
        if (low) await shot('pack');
      }, variant: ios);

      testWidgets('стикер', (tester) async {
        await open(tester);
        unawaited(showSticker(tester.element(find.byType(Navigator).last), collectionItem('sticker.01_hi')!));
        await settle(tester, 3);
        expect(tester.takeException(), isNull);
      }, variant: ios);
    });
  }
}

