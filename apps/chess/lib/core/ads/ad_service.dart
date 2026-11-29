import 'package:chess/core/ads/ad_telemetry.dart';
import 'package:chess/core/ads/yandex_ad_service.dart';
import 'package:chess/core/analytics/analytics.dart';
import 'package:chess/core/config/app_config.dart';
import 'package:chess/core/platform/apple_services.dart';
import 'package:chess/core/settings/core_settings.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

enum RewardOutcome {
  /// Ролик досмотрен, награда засчитана.
  rewarded,

  /// Закрыт раньше времени. Не ошибка: ругаться на передумавшего не за что.
  dismissed,

  /// Не загрузился или не показался.
  failed,
}

/// Реклама за интерфейсом: в сборке без рекламы на его месте [NoAdService].
abstract interface class AdService {
  bool get isAvailable;

  bool get isInterstitialReady;

  /// Загрузить межстраничную заранее, чтобы в конце партии не ждать сеть.
  void preloadInterstitial();

  /// Показать межстраничную, если она уже загружена. `true` — показана.
  Future<bool> showInterstitial();

  Future<RewardOutcome> showRewarded(String placement);

  Future<void> dispose();
}

final class NoAdService implements AdService {
  const NoAdService();

  @override
  bool get isAvailable => false;

  @override
  bool get isInterstitialReady => false;

  @override
  void preloadInterstitial() {}

  @override
  Future<bool> showInterstitial() async => false;

  @override
  Future<RewardOutcome> showRewarded(String placement) async =>
      RewardOutcome.failed;

  @override
  Future<void> dispose() async {}
}

final adServiceProvider = Provider<AdService>((ref) {
  final config = ref.watch(appConfigProvider);
  // Секрет «для своих» выключает рекламу целиком: SDK даже не поднимается.
  final unlockAll = ref.watch(coreSettingsProvider.select((s) => s.unlockAll));
  final AdService service = config.adsEnabled && !unlockAll
      ? YandexAdService(
          units: config.adUnits,
          ready: ref.watch(trackingConsentProvider).whenSettled,
          rewardedOnly: config.rewardedOnly,
          telemetry: adTelemetry(
            () =>
                ref.mounted ? ref.read(analyticsProvider) : const NoAnalytics(),
          ),
        )
      : const NoAdService();
  ref.onDispose(service.dispose);
  return service;
});
