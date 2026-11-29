import 'dart:convert';

import 'package:chess/core/analytics/analytics.dart';
import 'package:chess/core/config/app_config.dart';
import 'package:chess/core/storage/kv_store.dart';
import 'package:chess/features/menu/pack_offer.dart';
import 'package:chess/features/progress/progress.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../golden/harness.dart';

final class _Events implements Analytics {
  final events = <AnalyticsEvent>[];

  @override
  void send(AnalyticsEvent event) => events.add(event);
}

void main() {
  test(
    'одна попытка за запуск, неделя после показа, закрытые наборы и две партии',
    () async {
      final kv = MemoryKvStore();
      var today = DateTime.utc(2026, 12, 1);
      var rolls = 0;
      PackOfferPolicy launch({bool hit = true}) => PackOfferPolicy(
        kv,
        clock: () => today,
        draw: () {
          rolls++;
          return hit;
        },
      );
      bool check(PackOfferPolicy policy, {int games = 2, bool locked = true}) =>
          policy.shouldShow(completedGames: games, hasLockedPacks: locked);

      final shown = launch();
      expect(check(shown, games: 1), isFalse);
      expect(check(shown, locked: false), isFalse);
      expect(rolls, 0);
      expect(check(shown), isTrue);
      expect(check(shown), isFalse);
      final miss = launch(hit: false);
      expect(check(miss), isFalse);
      expect(check(miss), isFalse);
      await shown.recordShown();
      today = today.add(const Duration(days: 7, seconds: -1));
      final coolingDown = launch();
      expect(check(coolingDown), isFalse);
      today = today.add(const Duration(seconds: 1));
      expect(check(coolingDown), isTrue);
      expect(rolls, 3);
    },
  );

  for (final choice in ['browse', 'later', 'dismissed']) {
    testWidgets('панель пишет показ и $choice', (tester) async {
      final kv = MemoryKvStore()
        ..put(
          'progress',
          jsonEncode({
            'byLevel': {
              'novice': {'p': 2},
            },
            'dailyLast': dayId(DateTime.now()),
            'styles': ['pack.rome'],
          }),
        );
      final analytics = _Events();
      await setPhone(tester);
      await tester.pumpWidget(
        shell(
          kv: kv,
          config: const AppConfig(
            appName: 'Шахматы',
            packageName: 'ru.nightdevcraft.chess',
            version: '1.0.1',
            channelPrefix: 'chess',
            privacyPolicyUrl: '',
            adsEnabled: true,
          ),
          overrides: [
            analyticsProvider.overrideWithValue(analytics),
            packOfferPolicyProvider.overrideWithValue(
              PackOfferPolicy(kv, draw: () => true),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Попробуйте «Лес»'), findsOneWidget);
      expect(analytics.events.single.name, 'pack_offer_shown');
      switch (choice) {
        case 'browse':
          await tester.tap(find.text('Посмотреть наборы'));
        case 'later':
          await tester.tap(find.text('Позже'));
        default:
          await tester.tapAt(const Offset(40, 40));
      }
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 60));
      }
      final result = analytics.events
          .where((event) => event.name == 'pack_offer_choice')
          .single;
      expect(result.params, {'packs': 'pack.forest', 'choice': choice});
      expect(find.text('Попробуйте «Лес»'), findsNothing);
      if (choice == 'browse') {
        expect(find.textContaining('Наборы'), findsOneWidget);
      } else {
        expect(find.widgetWithText(FilledButton, 'Играть'), findsOneWidget);
      }
    });
  }
}
