import 'package:chess/app/env.dart';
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
