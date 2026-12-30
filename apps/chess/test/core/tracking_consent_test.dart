import 'package:chess/app/env.dart';
import 'package:chess/core/ads/yandex_ad_service.dart';
import 'package:chess/core/analytics/analytics.dart';
import 'package:chess/core/analytics/appmetrica_analytics.dart';
import 'package:chess/core/config/app_config.dart';
import 'package:chess/core/platform/apple_services.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const delay = Duration(milliseconds: 10);

  testWidgets('ATT ждёт активного окна и повторяет неопределённый запрос', (
    tester,
  ) async {
    final calls = <String>[];
    var answer = 'notDetermined';
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(const MethodChannel('chess/apple'), (
      call,
    ) async {
      calls.add(call.method);
      return call.method == 'requestTracking' ? answer : 'notDetermined';
    });
    final consent = TrackingConsent(
      ChannelAppleServices(buildAppConfig(), platform: TargetPlatform.iOS),
      enabled: true,
      launchDelay: delay,
    );
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    final launch = consent.askAtLaunch();
    expect(consent.askAtLaunch(), same(launch));
    await tester.pump(delay);
    expect(calls, isEmpty);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    await tester.pump(delay);
    expect(consent.isSettled, isFalse);
    expect(calls, ['trackingStatus', 'requestTracking']);
    answer = 'denied';
    await tester.pump(delay);
    await launch;
    expect(consent.isSettled, isTrue);
    expect(calls, [
      'trackingStatus',
      'requestTracking',
      'trackingStatus',
      'requestTracking',
    ]);
  });

  testWidgets(
    'Поздняя активация сцены не требует перезапуска и блокирует SDK до ответа',
    (tester) async {
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      final messenger = tester.binding.defaultBinaryMessenger;
      var attempts = 0;
      final started = <String>[];
      messenger.setMockMethodCallHandler(const MethodChannel('chess/apple'), (
        call,
      ) async {
        if (call.method == 'requestTracking' && ++attempts == 4) {
          return 'denied';
        }
        return 'notDetermined';
      });
      messenger.setMockMethodCallHandler(
        const MethodChannel('yandex_mobileads.mobileAds'),
        (call) async {
          started.add(call.method);
          return null;
        },
      );
      messenger.setMockMessageHandler(
        'dev.flutter.pigeon.appmetrica_plugin.AppMetricaPigeon.activate',
        (_) async {
          started.add('activate');
          return null;
        },
      );
      final consent = TrackingConsent(
        ChannelAppleServices(buildAppConfig(), platform: TargetPlatform.iOS),
        enabled: true,
        launchDelay: delay,
      );
      final ads = YandexAdService(
        units: const AdUnits(),
        ready: consent.whenSettled,
      );
      final analytics = AppMetricaAnalytics(
        apiKey: 'test',
        ready: consent.whenSettled,
      );
      final launch = consent.askAtLaunch();
      final init = ads.ensureInitialized();
      analytics.send(const AnalyticsEvent('app_open'));
      await tester.pump();
      for (var i = 0; i < 3; i++) {
        await tester.pump(delay);
      }
      expect(attempts, 3);
      expect(started, isEmpty);
      await tester.pump(delay * 2);
      expect(attempts, 4);
      expect(started, unorderedEquals(['activate', 'initialize']));
      await launch;
      await init;
    },
  );

  testWidgets(
    'После серии неопределённых ответов ATT ждёт возвращения в игру',
    (tester) async {
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      var attempts = 0;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('chess/apple'),
        (call) async {
          if (call.method == 'requestTracking' && ++attempts == 6) {
            return 'authorized';
          }
          return 'notDetermined';
        },
      );
      final consent = TrackingConsent(
        ChannelAppleServices(buildAppConfig(), platform: TargetPlatform.iOS),
        enabled: true,
        launchDelay: delay,
      );
      final launch = consent.askAtLaunch();
      await tester.pump();
      for (var i = 0; i < 8; i++) {
        await tester.pump(delay * 4);
      }
      expect(attempts, 5);
      expect(consent.isSettled, isFalse);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pump(delay);
      expect(attempts, 5);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      await tester.pump(delay);
      expect(consent.isSettled, isTrue);
      await launch;
    },
  );

  for (final status in ['authorized', 'denied', 'restricted']) {
    testWidgets('Сохранённый ответ $status не вызывает повторного окна', (
      tester,
    ) async {
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('chess/apple'),
        (call) async {
          expectSync(call.method, 'trackingStatus');
          return status;
        },
      );
      final consent = TrackingConsent(
        ChannelAppleServices(buildAppConfig(), platform: TargetPlatform.iOS),
        enabled: true,
        launchDelay: delay,
      );
      final launch = consent.askAtLaunch();
      await tester.pump();
      await tester.pump(delay);
      expect(consent.isSettled, isTrue);
      await launch;
    });
  }

  test('Ошибка канала или неизвестный ответ оставляет ATT неопределённым', () {
    expect(TrackingStatus.parse(null), TrackingStatus.notDetermined);
    expect(TrackingStatus.parse('unknown'), TrackingStatus.notDetermined);
  });
}
