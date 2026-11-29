import 'dart:async';

import 'package:chess/core/ads/yandex_ad_service.dart';
import 'package:chess/core/config/app_config.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('ошибка, таймаут и повторные колбэки РСЯ', (tester) async {
    const codec = StandardMethodCodec();
    final messenger = tester.binding.defaultBinaryMessenger;
    const init = MethodChannel('yandex_mobileads.mobileAds');
    const create = MethodChannel('yandex_mobileads.createAdLoader');
    final stages = <String>[];
    final loaderDestroyed = <int>[];
    final consent = Completer<void>();
    var initCount = 0;
    var loadCount = 0;
    var showCount = 0;

    Future<void> emit(String channel, Map<String, Object> event) =>
        messenger.handlePlatformMessage(
          channel,
          codec.encodeSuccessEnvelope(event),
          (_) {},
        );

    messenger.setMockMethodCallHandler(init, (call) async {
      initCount++;
      expectSync(call.method, 'initialize');
      return null;
    });
    messenger.setMockMethodCallHandler(create, (call) async {
      expectSync(call.method, 'interstitialAdLoader');
      final id = (call.arguments as Map)['id'] as int;
      final path = 'yandex_mobileads.interstitialAdLoader.$id';
      messenger.setMockMethodCallHandler(
        MethodChannel('$path.events'),
        (_) async => null,
      );
      messenger.setMockMethodCallHandler(MethodChannel(path), (command) async {
        if (command.method == 'destroy') loaderDestroyed.add(id);
        if (command.method == 'load') {
          final requestId = (command.arguments as Map)['requestId'] as int;
          switch (++loadCount) {
            case 1:
              // Нативный загрузчик так и не прислал ответ.
              break;
            case 2:
              await emit('$path.events', {
                'requestId': requestId,
                'name': 'onAdFailedToLoad',
                'code': 5,
                'description': 'no fill',
              });
            default:
              await emit('$path.events', {
                'requestId': requestId,
                'name': 'onAdLoaded',
                'id': loadCount,
              });
          }
        }
        return null;
      });
      return null;
    });

    for (final id in [3, 4]) {
      final path = 'yandex_mobileads.interstitialAd.$id';
      messenger.setMockMethodCallHandler(
        MethodChannel('$path.events'),
        (_) async => null,
      );
      messenger.setMockMethodCallHandler(MethodChannel(path), (call) async {
        if (call.method == 'show') {
          showCount++;
          for (final name
              in id == 3
                  ? ['onAdFailedToShow', 'onAdDismissed']
                  : [
                      'onAdShown',
                      'onAdShown',
                      'onAdImpression',
                      'onAdImpression',
                      'onAdDismissed',
                      'onAdDismissed',
                    ]) {
            await emit('$path.events', {
              'name': name,
              'description': 'expired',
            });
          }
        } else if (call.method == 'destroy') {
          await messenger.handlePlatformMessage('$path.events', null, (_) {});
        }
        return null;
      });
    }

    final service = YandexAdService(
      units: const AdUnits(),
      ready: consent.future,
      telemetry: (_, stage, {placement, reason}) =>
          stages.add(reason == null ? stage : '$stage/$reason'),
    );

    service.preloadInterstitial();
    await tester.pump(const Duration(seconds: 20));
    expect(initCount, 0);
    expect(loadCount, 0);
    consent.complete();
    await tester.pump();
    await tester.pump(const Duration(seconds: 20));
    expect(service.isInterstitialReady, isFalse);
    expect(stages, contains('load_failed/timeout'));
    expect(loaderDestroyed, hasLength(1));

    service.preloadInterstitial();
    await tester.pump();
    expect(service.isInterstitialReady, isFalse);
    expect(stages, contains('load_failed/sdk_5'));
    expect(loaderDestroyed, hasLength(2));

    service.preloadInterstitial();
    await tester.pump();
    expect(service.isInterstitialReady, isTrue);
    final failed = service.showInterstitial();
    await tester.pump();
    expect(await failed, isFalse);
    expect(stages, contains('show_failed/AdError'));

    service.preloadInterstitial();
    await tester.pump();
    final shown = service.showInterstitial();
    await tester.pump();
    expect(await shown, isTrue);
    expect(stages.where((stage) => stage == 'shown'), hasLength(1));
    expect(stages.where((stage) => stage == 'impression'), hasLength(1));
    expect(stages.where((stage) => stage == 'dismissed'), hasLength(1));
    expect(loaderDestroyed.toSet(), hasLength(4));
    expect(showCount, 2);
    await service.dispose();
  });
}
