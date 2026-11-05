import 'dart:async';

import 'package:chess/app/env.dart';
import 'package:chess/app/nav/app_nav.dart';
import 'package:chess/app/nav/app_route.dart';
import 'package:chess/core/storage/kv_store.dart';
import 'package:chess/features/board/board_painter.dart';
import 'package:chess/features/content/tips.dart';
import 'package:chess/features/events/seasonal_events.dart';
import 'package:chess/features/game/game_screen.dart';
import 'package:chess/features/menu/menu_screen.dart';
import 'package:chess/features/settings/rules_screen.dart';
import 'package:chess/features/settings/settings_screen.dart';
import 'package:chess/features/tutorial/tutorial_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../golden/duo_test.dart' show savedMatch;
import '../golden/harness.dart';

/// Свайп «назад» от левого края на iOS.
///
/// На телефоне разделы — ветки роутера, и меню открывало их переключением
/// ветки: под корнем ветки ничего нет, и жесту iOS некуда возвращать. Теперь
/// на iOS в телефонной раскладке раздел — push поверх меню с системным
/// переходом. В партии свайп делает то же, что кнопка «В меню»: снимает
/// экран, партия остаётся в сохранении (диалога у кнопки нет). Android
/// открывает разделы веткой, как раньше.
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

  Future<void> settle(WidgetTester tester, [int steps = 4]) async {
    for (var i = 0; i < steps; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  /// Палец от левого края окна вправо на 60 % ширины.
  Future<void> swipeBack(WidgetTester tester) async {
    final w = tester.view.physicalSize / tester.view.devicePixelRatio;
    final g = await tester.startGesture(Offset(1, w.height * 0.55));
    for (var i = 0; i < 12; i++) {
      await g.moveBy(Offset(w.width * 0.05, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await g.up();
    await settle(tester);
  }

  Future<void> start(WidgetTester tester, {KvStore? kv}) async {
    await setPhone(tester);
    await tester.pumpWidget(shell(kv: kv));
    await tester.pump(const Duration(milliseconds: 400));
    await settle(tester, 2);
  }

  Future<void> done(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
  }

  /// Как кнопка раздела в меню.
  Future<void> openSection(WidgetTester tester, int branch) async {
    unawaited(navOf(tester.element(find.byType(HomeScreen))).open(branch));
    await settle(tester);
  }

  List<AppRoute> stack(WidgetTester tester) =>
      [for (final e in delegateOf(tester).state.branches[AppBranch.play].entries) e.route];

  for (final (name, branch, screen) in const [
    ('настройки', AppBranch.settings, SettingsScreen),
    ('обучение', AppBranch.tutorial, TutorialScreen),
  ]) {
    testWidgets('$name: свайп от края — в меню', (tester) async {
      await start(tester);
      await openSection(tester, branch);
      expect(find.byType(screen), findsOneWidget);
      expect(delegateOf(tester).state.activeBranch, AppBranch.play);
      expect(stack(tester), hasLength(2));

      await swipeBack(tester);
      expect(find.byType(screen), findsNothing);
      expect(find.byType(MenuScreen), findsOneWidget);
      expect(stack(tester), hasLength(1));
      await done(tester);
    }, variant: ios);
  }

  testWidgets('правила из настроек: свайп — в настройки, ещё свайп — в меню', (tester) async {
    await start(tester);
    await openSection(tester, AppBranch.settings);
    unawaited(navOf(tester.element(find.byType(SettingsScreen))).push(const RulesRoute()));
    await settle(tester);
    expect(find.byType(RulesScreen), findsOneWidget);

    await swipeBack(tester);
    expect(find.byType(RulesScreen), findsNothing);
    expect(find.byType(SettingsScreen), findsOneWidget);

    await swipeBack(tester);
    expect(find.byType(SettingsScreen), findsNothing);
    expect(find.byType(MenuScreen), findsOneWidget);
    await done(tester);
  }, variant: ios);

  testWidgets('«В меню» в шапке раздела снимает экран', (tester) async {
    await start(tester);
    await openSection(tester, AppBranch.settings);
    await tester.tap(find.byIcon(Icons.arrow_back_rounded));
    await settle(tester);
    expect(find.byType(SettingsScreen), findsNothing);
    expect(stack(tester), hasLength(1));
    await done(tester);
  }, variant: ios);

  // Свайп и кнопка «В меню» в партии — одно и то же: экран снят без
  // диалога, партия сохранена и продолжается из меню.
  for (final bySwipe in const [true, false]) {
    testWidgets('партия: ${bySwipe ? 'свайп' : 'кнопка «В меню»'} — в меню, партия сохранена', (tester) async {
      final kv = await savedMatch(tester);
      await start(tester, kv: kv);
      unawaited(navOf(tester.element(find.byType(HomeScreen))).push(const GameRoute(ResumeMatch())));
      await settle(tester);
      expect(find.byType(GameScreen), findsOneWidget);

      if (bySwipe) {
        await swipeBack(tester);
      } else {
        await tester.tap(find.byIcon(Icons.arrow_back_rounded).first);
        await settle(tester);
      }
      expect(find.byType(GameScreen), findsNothing);
      expect(find.byType(MenuScreen), findsOneWidget);
      expect(find.byType(AlertDialog), findsNothing);
      expect(kv.get('match.current'), isNotNull);
      await done(tester);
    }, variant: ios);
  }

  testWidgets('Android: раздел из меню — ветка, как раньше', (tester) async {
    await start(tester);
    await openSection(tester, AppBranch.settings);
    expect(delegateOf(tester).state.activeBranch, AppBranch.settings);
    expect(stack(tester), hasLength(1));
    await done(tester);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));
}
