import 'dart:async';
import 'dart:convert';

import 'package:chess/app/nav/app_nav.dart';
import 'package:chess/app/nav/app_route.dart';
import 'package:chess/core/ads/ad_service.dart';
import 'package:chess/core/config/app_config.dart';
import 'package:chess/core/storage/kv_store.dart';
import 'package:chess/features/board/board_view.dart';
import 'package:chess/features/game/game_screen.dart';
import 'package:chess/features/game/match_controller.dart';
import 'package:chess/features/menu/menu_screen.dart';
import 'package:chess/features/menu/pack_offer.dart';
import 'package:chess/features/progress/pack_list.dart';
import 'package:chess/features/progress/progress.dart';
import 'package:chess/features/progress/progress_provider.dart';
import 'package:chess_engine/chess_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../golden/harness.dart';

const _offer = 'Попробуйте «Лес»';
const _match = MatchSummary(
  result: GameResult(GameEnd.stalemate),
  human: Side.white,
  level: BotLevel.novice,
  plies: 10,
  resigned: false,
  usedHints: 0,
  duration: Duration(minutes: 1),
);

Future<ProviderContainer> _openApp(
  WidgetTester tester,
  bool Function() draw, {
  bool dailyAvailable = false,
  bool review = false,
}) async {
  final kv = MemoryKvStore()
    ..put(
      'progress',
      jsonEncode({
        'byLevel': {
          'novice': {'p': 1},
        },
        if (!dailyAvailable) 'dailyLast': dayId(DateTime.now()),
        'styles': ['pack.rome'],
      }),
    );
  if (review) {
    final match = MatchController.fromPosition(
      fen:
          'r1bqkb1r/pppp1ppp/2n2n2/4p2Q/2B1P3/8/PPPP1PPP/RNB1K1NR w KQkq - 4 4',
      level: BotLevel.amateur,
    );
    kv
      ..put('match.current', jsonEncode(match.toJson()))
      ..put('core.reduceMotion', true)
      ..put('core.rate.wins', 2)
      ..put(
        'core.rate.firstSeen',
        DateTime.now().subtract(const Duration(days: 3)).millisecondsSinceEpoch,
      );
    match.dispose();
  }
  await setPhone(tester);
  await tester.pumpWidget(
    shell(
      kv: kv,
      config: AppConfig(
        appName: 'Шахматы',
        packageName: 'ru.nightdevcraft.chess',
        version: '1.0.1',
        channelPrefix: 'chess',
        privacyPolicyUrl: '',
        adsEnabled: true,
        distribution: review
            ? Distribution.resolve(
                flag: 'appstore',
                platform: TargetPlatform.iOS,
                packageName: 'ru.nightdevcraft.chess',
              )
            : Distribution.none,
      ),
      overrides: [
        adServiceProvider.overrideWithValue(const NoAdService()),
        packOfferPolicyProvider.overrideWithValue(
          PackOfferPolicy(kv, draw: draw),
        ),
      ],
    ),
  );
  await tester.pumpAndSettle();
  return ProviderScope.containerOf(tester.element(find.byType(MenuScreen)));
}

void main() {
  testWidgets('iOS: проверяет предложение после возврата по push/pop', (
    tester,
  ) async {
    var draws = 0;
    final container = await _openApp(tester, () {
      draws++;
      return false;
    });
    final delegate = delegateOf(tester);
    final menu = navOf(tester.element(find.byType(MenuScreen)));
    await menu.open(AppBranch.rules);
    await tester.pumpAndSettle();
    expect(delegate.state.active.top.route, isA<RulesRoute>());

    container.read(progressProvider.notifier).recordMatch(_match);
    await tester.pumpAndSettle();
    expect(draws, 0);

    await delegate.pop();
    await tester.pumpAndSettle();
    expect(draws, 1);
    expect(find.text(_offer), findsNothing);

    await menu.open(AppBranch.rules);
    await tester.pumpAndSettle();
    await delegate.pop();
    await tester.pumpAndSettle();
    expect(draws, 1);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('Android: ждёт меню и закрытия листа, CTA возвращает на наборы', (
    tester,
  ) async {
    var draws = 0;
    final container = await _openApp(tester, () {
      draws++;
      return true;
    });
    final delegate = delegateOf(tester);

    await delegate.goBranch(AppBranch.styles);
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Доски'));
    await tester.pumpAndSettle();
    expect(
      DefaultTabController.of(tester.element(find.byType(TabBar))).index,
      1,
    );

    await delegate.goBranch(AppBranch.play);
    await tester.pumpAndSettle();
    final menuNavigator = Navigator.of(tester.element(find.byType(MenuScreen)));
    unawaited(
      showModalBottomSheet<void>(
        context: tester.element(find.byType(MenuScreen)),
        builder: (_) => const Text('Другой лист'),
      ),
    );
    await tester.pumpAndSettle();
    await delegate.goBranch(AppBranch.rules);
    await tester.pumpAndSettle();

    container.read(progressProvider.notifier).recordMatch(_match);
    await tester.pumpAndSettle();
    expect(draws, 0);
    await delegate.goBranch(AppBranch.play);
    await tester.pumpAndSettle();
    expect(find.text('Другой лист'), findsOneWidget);
    expect(draws, 0);
    expect(find.text(_offer), findsNothing);

    menuNavigator.pop();
    await tester.pumpAndSettle();
    expect(draws, 1);
    expect(find.text(_offer), findsOneWidget);
    await tester.tap(find.text('Посмотреть наборы'));
    await tester.pumpAndSettle();
    expect(delegate.state.activeBranch, AppBranch.styles);
    expect(
      DefaultTabController.of(tester.element(find.byType(TabBar))).index,
      0,
    );
    expect(find.byType(PackList), findsOneWidget);
  });

  testWidgets('награда дня получает приоритет без расходования попытки', (
    tester,
  ) async {
    var draws = 0;
    final container = await _openApp(tester, () {
      draws++;
      return true;
    }, dailyAvailable: true);
    expect(find.text('Награда дня'), findsOneWidget);
    expect(draws, 0);
    container.read(progressProvider.notifier).recordMatch(_match);
    Navigator.of(tester.element(find.byType(AlertDialog))).pop();
    await tester.pumpAndSettle();
    expect(draws, 0);

    final delegate = delegateOf(tester);
    await delegate.goBranch(AppBranch.rules);
    await tester.pumpAndSettle();
    await delegate.goBranch(AppBranch.play);
    await tester.pumpAndSettle();
    expect(draws, 1);
    expect(find.text(_offer), findsOneWidget);
  });

  testWidgets('iOS: запрос оценки освобождает следующий вход в меню', (
    tester,
  ) async {
    var reviewRequests = 0;
    const channel = MethodChannel('chess/apple');
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'requestReview') {
        reviewRequests++;
        return true;
      }
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    var draws = 0;
    await _openApp(tester, () {
      draws++;
      return true;
    }, review: true);
    final delegate = delegateOf(tester);
    unawaited(delegate.push(const GameRoute(ResumeMatch())));
    await tester.pumpAndSettle();
    final board = tester.widget<BoardView>(find.byType(BoardView).first);
    board.onTapSquare!(Square.fromName('h5'));
    board.onTapSquare!(Square.fromName('f7'));
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 350));
    }
    expect(find.byType(GameResultSheet), findsOneWidget);
    expect(draws, 0);

    final menuButton = find.descendant(
      of: find.byType(GameResultSheet),
      matching: find.byType(OutlinedButton),
    );
    await tester.tap(menuButton);
    await tester.pumpAndSettle();
    expect(reviewRequests, 1);
    expect(delegate.state.active.top.route, isA<HomeRoute>());
    expect(draws, 0);
    expect(find.text(_offer), findsNothing);

    final menu = navOf(tester.element(find.byType(MenuScreen)));
    await menu.open(AppBranch.rules);
    await tester.pumpAndSettle();
    await delegate.pop();
    await tester.pumpAndSettle();
    expect(draws, 1);
    expect(find.text(_offer), findsOneWidget);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
}
