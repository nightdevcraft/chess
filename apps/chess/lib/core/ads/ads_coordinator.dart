import 'package:chess/core/ads/ad_service.dart';
import 'package:chess/core/ads/interstitial_policy.dart';
import 'package:chess/core/analytics/analytics.dart';
import 'package:chess/core/platform/apple_services.dart';
import 'package:chess/core/remote_config/remote_config.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Единственная точка, через которую приложение показывает рекламу. Экраны
/// не зовут SDK напрямую — только сюда, и правила частоты не обойти.
///
/// Рекламы при открытии (холодный старт, возврат в приложение) нет ни на одной
/// платформе — намеренно: раздражает сильнее всего и портит отзывы. Без
/// нажатия человека реклама показывается только между партиями.
final class AdsCoordinator {
  AdsCoordinator({
    required this.service,
    required this.policy,
    required Analytics Function() analytics,
    TrackingConsent? tracking,
  }) : _analytics = analytics,
       _tracking = tracking;

  final AdService service;
  final InterstitialPolicy policy;
  final Analytics Function() _analytics;

  /// iOS: запрос ATT перед первым показом. `null` — не нужен.
  final TrackingConsent? _tracking;

  /// Партия началась: самое время загрузить межстраничную на её конец.
  void onGameStarted() => service.preloadInterstitial();

  void onGameFinished() => policy.onGameFinished();

  /// Партия закончилась и экран итога закрыт. Показывает межстраничную, если
  /// правила разрешают. Во время партии не вызывается.
  Future<bool> onBetweenGames() async {
    if (!service.isAvailable) return false;
    if (!policy.canShow(betweenGames: true)) return false;
    await _tracking?.askBeforeAd();
    final shown = await service.showInterstitial();
    if (shown) {
      policy.onInterstitialShown();
      _analytics().send(const AnalyticsEvent('ad_interstitial'));
    }
    return shown;
  }

  /// Ролик с вознаграждением — только по нажатию человека. [placement] —
  /// за что награда: `style`, `hint`, `rematch`.
  Future<RewardOutcome> showRewarded(String placement) async {
    _analytics().send(AnalyticsEvent('ad_reward_request', {'placement': placement}));
    // Загрузка рекламы ответа не ждёт, показ — ждёт. Ответ на награду не
    // влияет.
    await _tracking?.askBeforeAd();
    final outcome = await service.showRewarded();
    if (outcome == RewardOutcome.rewarded) policy.onRewardedWatched();
    _analytics().send(AnalyticsEvent('ad_reward_result', {'placement': placement, 'outcome': outcome.name}));
    return outcome;
  }
}

/// Счётчики частоты живут всю сессию и не сбрасываются, когда меняются
/// настройки метрики или конфиг.
final interstitialPolicyProvider = Provider<InterstitialPolicy>((ref) {
  final policy = InterstitialPolicy(rules: ref.read(remoteConfigProvider).interstitial);
  ref.listen(remoteConfigProvider.select((c) => c.interstitial), (_, rules) => policy.rules = rules);
  return policy;
});

final adsCoordinatorProvider = Provider<AdsCoordinator>(
  (ref) => AdsCoordinator(
    service: ref.watch(adServiceProvider),
    policy: ref.watch(interstitialPolicyProvider),
    analytics: () => ref.read(analyticsProvider),
    tracking: ref.watch(trackingConsentProvider),
  ),
);
