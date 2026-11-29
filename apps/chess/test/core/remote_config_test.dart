import 'dart:async';

import 'package:chess/core/ads/ad_rules.dart';
import 'package:chess/core/remote_config/remote_config.dart';
import 'package:chess/core/storage/kv_store.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('разбор полного документа', () {
    final c = RemoteConfig.tryParse('''
{
  "version": 1,
  "ads": {
    "interstitial": {"minIntervalSec": 240, "firstAfterGames": 2, "maxPerSession": 5},
    "banner": false
  },
  "app": {"dailyRewardDays": 7}
}''')!;
    expect(c.interstitial.minInterval, const Duration(seconds: 240));
    expect(c.interstitial.firstAfterGames, 2);
    expect(c.interstitial.maxPerSession, 5);
    expect(c.bannerEnabled, isFalse);
    expect(c.app['dailyRewardDays'], 7);
  });

  test('битые поля — значения по умолчанию', () {
    final c = RemoteConfig.tryParse(
      '{"ads": {"interstitial": {"minIntervalSec": "много", "firstAfterGames": -3}}}',
    )!;
    const d = RemoteConfig.defaults;
    expect(c.interstitial.minInterval, d.interstitial.minInterval);
    expect(c.interstitial.firstAfterGames, d.interstitial.firstAfterGames);
  });

  test('опасные значения ограничены снизу', () {
    final c = RemoteConfig.tryParse(
      '{"ads": {"interstitial": {"minIntervalSec": 0, "firstAfterLaunchSec": 0, '
      '"firstAfterGames": 0, "everyGames": 0, "afterRewardedSec": 0, "maxPerSession": 0}}}',
    )!;
    final i = c.interstitial;
    expect(i.minInterval, InterstitialRules.minIntervalFloor);
    expect(i.firstAfterLaunch, InterstitialRules.firstAfterLaunchFloor);
    expect(i.firstAfterGames, 1);
    expect(i.everyGames, 1);
    expect(i.afterRewardedCooldown, InterstitialRules.afterRewardedFloor);
    expect(i.maxPerSession, InterstitialRules.maxPerSessionCeil);
  });

  test('не JSON — null', () {
    expect(RemoteConfig.tryParse('<html>'), isNull);
    expect(RemoteConfig.tryParse('[1,2]'), isNull);
  });

  test('загрузчик кэширует удачный ответ и игнорирует мусор', () async {
    final kv = MemoryKvStore();
    var body = '{"ads": {"banner": false}}';
    final loader = RemoteConfigLoader(
      url: 'https://example.com/config.json',
      kv: kv,
      fetch: (_, _) async => body,
    );
    expect(loader.cached().bannerEnabled, isTrue);
    expect((await loader.refresh())!.bannerEnabled, isFalse);
    expect(loader.cached().bannerEnabled, isFalse);

    body = 'oops';
    expect(await loader.refresh(), isNull);
    expect(loader.cached().bannerEnabled, isFalse);
  });

  test('без https не ходит в сеть', () async {
    var called = false;
    final loader = RemoteConfigLoader(
      url: 'http://example.com/config.json',
      kv: MemoryKvStore(),
      fetch: (_, _) async {
        called = true;
        return '{}';
      },
    );
    expect(await loader.refresh(), isNull);
    expect(called, isFalse);
  });

  test(
    'параллельные обновления применяются по порядку и сохраняют кэш при сбое',
    () async {
      const oldBody = '{"app":{"revision":"old"}}';
      const newBody = '{"app":{"revision":"new"}}';
      final kv = MemoryKvStore();
      final first = Completer<String>();
      final second = Completer<String>();
      final failed = Completer<String>();
      final responses = [first, second, failed];
      var fetches = 0;
      final loader = RemoteConfigLoader(
        url: 'https://example.com/config.json',
        kv: kv,
        fetch: (_, _) => responses[fetches++].future,
      );
      final container = ProviderContainer.test(
        overrides: [remoteConfigLoaderProvider.overrideWithValue(loader)],
      );
      final notifier = container.read(remoteConfigProvider.notifier);

      final startup = notifier.refresh();
      final resume = notifier.refresh();
      final retry = notifier.refresh();

      // Второй ответ готов раньше первого. Запросы должны пройти по очереди.
      second.complete(newBody);
      await Future<void>.delayed(Duration.zero);
      expect(fetches, 1);

      first.complete(oldBody);
      await startup;
      await resume;
      expect(container.read(remoteConfigProvider).app['revision'], 'new');
      expect(kv.get<String>('core.remoteConfig.raw'), newBody);

      failed.completeError(StateError('сеть недоступна'));
      await retry;
      expect(fetches, 3);
      expect(container.read(remoteConfigProvider).app['revision'], 'new');
      expect(loader.cached().app['revision'], 'new');
      expect(kv.get<String>('core.remoteConfig.raw'), newBody);
    },
  );
}
