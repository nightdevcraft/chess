import 'dart:async';

import 'package:adaptive_nav/adaptive_nav.dart';
import 'package:chess/app/env.dart';
import 'package:chess/app/nav/app_route.dart';
import 'package:chess/features/board/board_painter.dart';
import 'package:chess/features/content/tips.dart';
import 'package:chess/features/events/seasonal_events.dart';
import 'package:chess/features/game/game_screen.dart';
import 'package:chess/features/game/match_controller.dart';
import 'package:chess/features/game/match_state.dart';
import 'package:chess_engine/chess_engine.dart' hide File;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../golden/duo_test.dart' show savedMatch;
import '../golden/foldables.dart';
import '../golden/harness.dart';

/// Поворот и смена позы iPhone Duo не начинают партию сначала: экран
/// партии, контроллер, позиция, история ходов и выбранная фигура — те же до
/// и после. Посреди партии, посреди хода, пока «думает» компьютер (заглушка
/// с задержкой по часам теста — не Stockfish), вдвоём и с открытым меню.
void main() {
  setUpAll(() {
    tipClock = () => DateTime(2026, 10, 4);
    eventClock = () => DateTime(2026, 10, 4);
    debugBoardClock = () => DateTime(2026, 10, 4);
    debugDevToolsOverride = false;
  });
  tearDownAll(() {
    tipClock = DateTime.now;
    eventClock = DateTime.now;
    debugBoardClock = DateTime.now;
    debugDevToolsOverride = null;
  });

  final ios = TargetPlatformVariant.only(TargetPlatform.iOS);

  /// Все позы: поворот обоих экранов, сложить и разложить, полуоткрыть и
  /// раскрыть (полуоткрытая выглядит как плоская).
  const tour = [
    kDuoPoseInnerPortrait,
    kDuoPoseInnerLandscape,
    kDuoPoseInnerLandscapeHalfOpen,
    kDuoPoseInnerPortraitHalfOpen,
    kDuoPoseOuterPortrait,
    kDuoPoseOuterLandscapeLeft,
    kDuoPoseOuterLandscapeRight,
    kDuoPoseOuterPortrait,
    kDuoPoseInnerLandscape,
    kDuoPoseOuterLandscapeLeft,
    kDuoPoseInnerPortrait,
  ];

  Future<void> settle(WidgetTester tester, [int steps = 4]) async {
    for (var i = 0; i < steps; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  Future<ValueNotifier<SystemGeometry>> open(
    WidgetTester tester, {
    bool duo = false,
    Duration think = Duration.zero,
  }) async {
    kDuoPoseInnerPortrait.apply(tester);
    final geometry = ValueNotifier(kDuoPoseInnerPortrait.system);
    addTearDown(geometry.dispose);
    final kv = await savedMatch(tester, duo: duo);
    await tester.pumpWidget(
      ValueListenableBuilder<SystemGeometry>(
        valueListenable: geometry,
        builder: (_, g, child) => SystemGeometryScope(geometry: g, child: child!),
        child: shell(kv: kv, engine: StubEngine(delay: think)),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));
    unawaited(delegateOf(tester).push(GameRoute(ResumeMatch(duo: duo))));
    await settle(tester, 4);
    return geometry;
  }

  /// Новая поза: окно и то, что сообщает adaptive_nav_ios, — одним кадром,
  /// как на устройстве; потом переход доходит до конца.
  Future<void> pose(WidgetTester tester, ValueNotifier<SystemGeometry> geometry, DuoPose to) async {
    to.apply(tester);
    geometry.value = to.system;
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 400));
  }

  State<GameScreen> game(WidgetTester tester) => tester.state(find.byType(GameScreen));

  /// Что видит игрок: позиция, история ходов, фаза, выбранная фигура.
  (String, String, MatchPhase, Square?) snapshot(MatchController c) =>
      (c.value.position.fen, c.value.game.sans.join(" "), c.value.phase, c.value.selected);

  Future<void> tourUnchanged(WidgetTester tester, ValueNotifier<SystemGeometry> geometry) async {
    final screen = game(tester);
    final c = matchOf(screen)!;
    final before = snapshot(c);
    for (final p in tour) {
      await pose(tester, geometry, p);
      expect(game(tester), same(screen), reason: 'экран партии создан заново: $p');
      expect(matchOf(game(tester)), same(c), reason: 'контроллер другой: $p');
      expect(snapshot(c), before, reason: 'партия изменилась: $p');
    }
  }

  Future<void> done(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
  }

  testWidgets('посреди партии', (tester) async {
    final geometry = await open(tester);
    expect(matchOf(game(tester))!.value.phase, MatchPhase.humanMove);
    await tourUnchanged(tester, geometry);
    await done(tester);
  }, variant: ios);

  testWidgets('посреди хода: выбранная фигура остаётся', (tester) async {
    final geometry = await open(tester);
    final c = matchOf(game(tester))!;
    c.tapSquare(Square.fromName('f3'));
    await tester.pump();
    expect(c.value.selected, Square.fromName('f3'));
    await tourUnchanged(tester, geometry);
    await done(tester);
  }, variant: ios);

  testWidgets('пока думает компьютер: ход доходит до конца, партия та же', (tester) async {
    final geometry = await open(tester, think: const Duration(seconds: 3));
    final screen = game(tester);
    final c = matchOf(screen)!;
    final plies = c.value.game.sans.length;
    c.tapSquare(Square.fromName('a2'));
    await tester.pump();
    c.tapSquare(Square.fromName('a3'));
    await tester.pump(const Duration(milliseconds: 600));
    expect(c.value.phase, MatchPhase.aiThinking);
    for (final p in tour.take(5)) {
      await pose(tester, geometry, p);
      expect(game(tester), same(screen), reason: '$p');
      expect(matchOf(game(tester)), same(c), reason: '$p');
    }
    await settle(tester, 12);
    expect(c.value.phase, MatchPhase.humanMove, reason: 'компьютер не сходил');
    expect(c.value.game.sans.length, plies + 2, reason: 'ход человека и ответ компьютера');
    await done(tester);
  }, variant: ios);

  testWidgets('вдвоём', (tester) async {
    final geometry = await open(tester, duo: true);
    final c = matchOf(game(tester))!;
    expect(c.value.duo, isTrue);
    c.tapSquare(Square.fromName('e2'));
    c.tapSquare(Square.fromName('e4'));
    await settle(tester, 3);
    await tourUnchanged(tester, geometry);
    await done(tester);
  }, variant: ios);

  testWidgets('с открытым меню партии', (tester) async {
    final geometry = await open(tester);
    await tester.tap(find.byTooltip('Меню партии').first);
    await settle(tester, 2);
    expect(find.text('Сдаться'), findsOneWidget);
    await tourUnchanged(tester, geometry);
    expect(find.text('Сдаться'), findsOneWidget, reason: 'меню закрылось');
    await done(tester);
  }, variant: ios);
}
