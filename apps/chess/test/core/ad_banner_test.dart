import 'dart:async';

import 'package:chess/core/ads/ad_banner.dart';
import 'package:chess/core/ads/ad_service.dart';
import 'package:chess/core/ads/yandex_ad_service.dart';
import 'package:chess/core/config/app_config.dart';
import 'package:chess/core/remote_config/remote_config.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yandex_mobileads/mobile_ads.dart';

final class _Config extends RemoteConfigNotifier {
  @override
  RemoteConfig build() => const RemoteConfig(bannerEnabled: false);

  void enable(bool enabled) => state = RemoteConfig(bannerEnabled: enabled);
}

void main() {
  testWidgets(
    'баннер ждёт SDK, использует ширину панели и реагирует на конфиг',
    (tester) async {
      const codec = StandardMethodCodec();
      final messenger = tester.binding.defaultBinaryMessenger;
      final initialization = Completer<void>();
      var initCount = 0;
      var destroyed = 0;
      var bannerWidth = 0;
      final stages = <String>[];
      messenger.setMockMethodCallHandler(
        const MethodChannel('yandex_mobileads.mobileAds'),
        (call) async {
          initCount++;
          await initialization.future;
          return null;
        },
      );
      messenger.setMockMethodCallHandler(SystemChannels.platform_views, (
        call,
      ) async {
        if (call.method == 'resize') return call.arguments;
        if (call.method != 'create') return null;
        final params = call.arguments as Map;
        final args =
            const StandardMessageCodec().decodeMessage(
                  ByteData.sublistView(params['params'] as Uint8List),
                )
                as Map;
        bannerWidth = args['width'] as int;
        final name = 'yandex_mobileads.bannerAd.${args['id']}';
        messenger.setMockMethodCallHandler(
          MethodChannel('$name.events'),
          (_) async => null,
        );
        messenger.setMockMethodCallHandler(MethodChannel(name), (
          command,
        ) async {
          if (command.method == 'load') {
            for (final event in [
              {'name': 'onAdLoaded', 'width': bannerWidth, 'height': 50},
              {'name': 'onImpression'},
            ]) {
              await messenger.handlePlatformMessage(
                '$name.events',
                codec.encodeSuccessEnvelope(event),
                (_) {},
              );
            }
          }
          if (command.method == 'destroy') destroyed++;
          return null;
        });
        return params['id'];
      });

      final service = YandexAdService(
        units: const AdUnits(),
        telemetry: (_, stage, {placement, reason}) =>
            stages.add('$stage/$placement'),
      );
      final container = ProviderContainer(
        overrides: [
          adServiceProvider.overrideWithValue(service),
          remoteConfigProvider.overrideWith(_Config.new),
        ],
      );
      addTearDown(container.dispose);
      final config = container.read(remoteConfigProvider.notifier) as _Config;
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            home: Center(
              child: SizedBox(
                width: 250,
                child: AdBannerScaffold(
                  placement: 'stats',
                  appBar: null,
                  bottomInset: 34,
                  body: (scrollEnd) => ListView(
                    padding: EdgeInsets.only(bottom: scrollEnd),
                    children: const [SizedBox(height: 1000)],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      final list = find.byType(ListView);
      final scroll = find.byType(Scrollable);
      final initialBottom = tester.getBottomRight(scroll).dy;
      final position = tester.state<ScrollableState>(scroll).position;
      position.jumpTo(100);
      expect(
        tester.widget<ListView>(list).padding,
        const EdgeInsets.only(bottom: 58),
      );
      expect(initCount, 0);

      config.enable(true);
      await tester.pump();
      expect(initCount, 1);
      expect(find.byType(AdWidget, skipOffstage: false), findsNothing);
      config.enable(false);
      await tester.pump();
      initialization.complete();
      await tester.pump();
      expect(find.byType(AdWidget, skipOffstage: false), findsNothing);

      config.enable(true);
      await tester.pumpAndSettle();
      expect(find.byType(AdWidget), findsOneWidget);
      expect(initCount, 1);
      expect(bannerWidth, 250);
      expect(
        tester.widget<ListView>(list).padding,
        const EdgeInsets.only(bottom: 24),
      );
      final ad = find.byType(AdWidget);
      expect(tester.getBottomRight(scroll).dy, tester.getTopLeft(ad).dy);
      expect(tester.getBottomRight(ad).dy, initialBottom - 34);
      expect(tester.state<ScrollableState>(scroll).position.pixels, 100);
      expect(stages, containsAllInOrder(['loaded/stats', 'impression/stats']));

      config.enable(false);
      await tester.pumpAndSettle();
      expect(find.byType(AdWidget, skipOffstage: false), findsNothing);
      expect(destroyed, 1);
      expect(tester.getBottomRight(scroll).dy, initialBottom);
      expect(
        tester.widget<ListView>(list).padding,
        const EdgeInsets.only(bottom: 58),
      );
      expect(tester.state<ScrollableState>(scroll).position.pixels, 100);
      await tester.pumpWidget(const SizedBox());
      await service.dispose();
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );
}
