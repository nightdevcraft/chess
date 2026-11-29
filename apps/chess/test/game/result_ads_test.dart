import 'dart:async';
import 'dart:convert';

import 'package:chess/app/nav/app_route.dart';
import 'package:chess/core/ads/ad_rules.dart';
import 'package:chess/core/ads/ad_service.dart';
import 'package:chess/core/ads/ads_coordinator.dart';
import 'package:chess/core/ads/interstitial_policy.dart';
import 'package:chess/core/storage/kv_store.dart';
import 'package:chess/features/board/board_view.dart';
import 'package:chess/features/game/game_screen.dart';
import 'package:chess/features/game/match_controller.dart';
import 'package:chess_engine/chess_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../golden/harness.dart';

final class _Ads implements AdService {
  _Ads({required this.isInterstitialReady});

  @override
  bool get isAvailable => true;

  @override
  final bool isInterstitialReady;

  int preloads = 0;
  int shows = 0;
  final failure = Completer<bool>();

  @override
  void preloadInterstitial() => preloads++;

  @override
  Future<bool> showInterstitial() {
    shows++;
    return failure.future;
  }

  @override
  Future<RewardOutcome> showRewarded(String placement) async =>
      RewardOutcome.failed;

  @override
  Future<void> dispose() async {}
}

void main() {
  for (final (action, ready) in [
    ('Menu', false),
    ('Play again', true),
    ('back', false),
  ]) {
    testWidgets('итог: $action, один выход при пропуске или сбое рекламы', (
      tester,
    ) async {
      await setPhone(tester);
      final controller = MatchController.fromPosition(
        fen:
            'r1bqkb1r/pppp1ppp/2n2n2/4p2Q/2B1P3/8/PPPP1PPP/RNB1K1NR w KQkq - 4 4',
        level: BotLevel.amateur,
      );
      final kv = MemoryKvStore()
        ..put('match.current', jsonEncode(controller.toJson()))
        ..put('core.reduceMotion', true);
      controller.dispose();
      final ads = _Ads(isInterstitialReady: ready);
      final policy = InterstitialPolicy(
        rules: const InterstitialRules(
          firstAfterLaunch: Duration.zero,
          firstAfterGames: 1,
        ),
      );
      await tester.pumpWidget(
        shell(
          kv: kv,
          lang: 'en',
          overrides: [
            adServiceProvider.overrideWithValue(ads),
            interstitialPolicyProvider.overrideWithValue(policy),
          ],
        ),
      );
      await tester.pumpAndSettle();
      final nav = delegateOf(tester);
      unawaited(nav.push(const GameRoute(ResumeMatch())));
      await tester.pumpAndSettle();
      expect(ads.preloads, 1, reason: 'Восстановленная партия готовит рекламу');
      expect(ads.shows, 0);

      if (action == 'Menu') {
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await tester.pump();
        expect(ads.preloads, 2, reason: 'После фона загрузку можно повторить');
        expect(ads.shows, 0);
      }

      final board = tester.widget<BoardView>(find.byType(BoardView).first);
      board.onTapSquare!(Square.fromName('h5'));
      board.onTapSquare!(Square.fromName('f7'));
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 350));
      }
      expect(find.byType(GameResultSheet), findsOneWidget);
      expect(kv.contains('match.current'), isFalse);
      expect(policy.gamesFinished, 1);
      expect(ads.shows, 0);

      if (action == 'back') {
        final sheet = tester.element(find.byType(GameResultSheet));
        unawaited(Navigator.of(sheet).maybePop());
      } else {
        final type = action == 'Menu' ? OutlinedButton : FilledButton;
        final button = find.descendant(
          of: find.byType(GameResultSheet),
          matching: find.widgetWithText(type, action),
        );
        final widget = tester.widget<ButtonStyleButton>(button);
        // Два события до окончания анимации закрытия листа.
        widget.onPressed!();
        widget.onPressed!();
      }
      await tester.pumpAndSettle();
      expect(ads.shows, ready ? 1 : 0);

      if (ready) {
        expect(
          find.byType(GameScreen),
          findsOneWidget,
          reason: 'Результат показа ещё неизвестен',
        );
        ads.failure.complete(false);
        await tester.pumpAndSettle();
      }
      final playStack = nav.state.branches[AppBranch.play].entries;
      expect(playStack, hasLength(action == 'Play again' ? 2 : 1));
      expect(policy.shownThisSession, 0);
      expect(find.byType(GameResultSheet), findsNothing);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 10));
    });
  }
}
