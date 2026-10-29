import 'package:chess/core/ads/ad_rules.dart';
import 'package:chess/core/remote_config/remote_config.dart';
import 'package:chess/core/storage/kv_store.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('разбор полного документа', () {
    final c = RemoteConfig.tryParse('''
{
  "version": 1,
  "ads": {
    "interstitial": {"minIntervalSec": 240, "firstAfterGames": 2, "maxPerSession": 5},
    "appOpen": {"enabled": false},
    "banner": false
  },
  "app": {"dailyRewardDays": 7}
}''')!;
    expect(c.interstitial.minInterval, const Duration(seconds: 240));
    expect(c.interstitial.firstAfterGames, 2);
    expect(c.interstitial.maxPerSession, 5);
    expect(c.appOpen.enabled, isFalse);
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
}
